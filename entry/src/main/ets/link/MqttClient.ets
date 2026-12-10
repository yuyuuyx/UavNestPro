import { socket } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Logger } from '../common/Logger';

/** MQTT 连接状态。 */
export enum MqttState {
  /** 未连接。 */
  Idle = 0,
  /** 正在连接。 */
  Connecting = 1,
  /** 已连接。 */
  Connected = 2,
  /** 已断开。 */
  Disconnected = 3,
  /** 连接失败。 */
  Failed = 4
}

/** 连接参数。 */
export class MqttOptions {
  host: string = '';
  port: number = 1883;
  clientId: string = '';
  username: string = '';
  password: string = '';
  keepAlive: number = 60;
}

/**
 * 极简 MQTT 3.1.1 客户端（TCP，无 TLS）。
 *
 * 只实现本项目需要的报文：CONNECT/CONNACK、SUBSCRIBE/SUBACK、PUBLISH、PUBACK、
 * PINGREQ/PINGRESP、DISCONNECT；QoS 支持 0 与 1。断线重连由上层 {@link DeviceLink} 控制。
 */
export class MqttClient {
  private tcp: socket.TCPSocket | null = null;
  private options: MqttOptions = new MqttOptions();
  private incoming: number[] = [];
  private outgoingId: number = 1;
  private pingTimer: number = -1;
  private stateValue: MqttState = MqttState.Idle;
  /** 是否正在连接中，避免并发 connect 触发 socket 2301115 */
  private connecting: boolean = false;

  /** 状态变化回调。 */
  onState: (state: MqttState, detail: string) => void = () => {
  };

  /** 收到订阅消息回调。 */
  onMessage: (topic: string, payload: string) => void = () => {
  };

  /**
   * 当前状态。
   *
   * @returns 状态
   */
  getState(): MqttState {
    return this.stateValue;
  }

  /**
   * 建立连接并发送 CONNECT。
   *
   * @param options 连接参数
   * @returns 是否完成 TCP 连接与 CONNECT 发送
   */
  async connect(options: MqttOptions): Promise<boolean> {
    /* 上一次连接还没结束就不再重复发起，否则 socket 会返回 2301115 */
    if (this.connecting) {
      Logger.info('mqtt connect ignored: previous attempt still in progress');
      return false;
    }
    this.connecting = true;
    try {
      return await this.connectInternal(options);
    } finally {
      this.connecting = false;
    }
  }

  private async connectInternal(options: MqttOptions): Promise<boolean> {
    this.closeQuietly();
    /* 给 netstack 一点时间真正释放上一个 socket，否则会报 2301115 */
    await new Promise<void>((resolve: () => void) => {
      setTimeout(() => {
        resolve();
      }, 300);
    });
    this.options = options;
    this.setState(MqttState.Connecting, 'connecting ' + options.host + ':' + options.port.toString());
    const tcp: socket.TCPSocket = socket.constructTCPSocketInstance();
    this.tcp = tcp;
    tcp.on('message', (info: socket.SocketMessageInfo) => {
      this.onData(info.message);
    });
    tcp.on('close', () => {
      this.stopPing();
      if (this.stateValue === MqttState.Connected) {
        this.setState(MqttState.Disconnected, 'closed by peer');
      }
    });
    tcp.on('error', (error: BusinessError) => {
      this.stopPing();
      this.setState(MqttState.Failed, 'socket error ' + error.message);
    });
    try {
      const address: socket.NetAddress = {
        address: options.host,
        port: options.port,
        family: 1
      };
      const connectOptions: socket.TCPConnectOptions = {
        address: address,
        timeout: 8000
      };
      await tcp.connect(connectOptions);
    } catch (error) {
      this.setState(MqttState.Failed, 'connect failed: ' + JSON.stringify(error));
      this.closeQuietly();
      return false;
    }
    await this.send(MqttClient.buildConnect(options));
    return true;
  }

  /**
   * 断开连接。
   */
  disconnect(): void {
    if (this.tcp !== null && this.stateValue === MqttState.Connected) {
      this.send([0xE0, 0x00]);
    }
    this.stopPing();
    this.closeQuietly();
    this.setState(MqttState.Idle, 'idle');
  }

  /**
   * 订阅主题（QoS 0）。
   *
   * @param topic 主题
   * @returns 是否已发送
   */
  subscribe(topic: string): boolean {
    const id: number = this.nextId();
    const body: number[] = [MqttClient.hi(id), MqttClient.lo(id)];
    MqttClient.push(body, MqttClient.encodeString(topic));
    body.push(0);
    this.send(MqttClient.packet(0x82, body));
    return this.stateValue === MqttState.Connected;
  }

  /**
   * 发布消息。
   *
   * @param topic 主题
   * @param payload 文本负载
   * @param qos 0 或 1
   * @returns 是否已发送
   */
  publish(topic: string, payload: string, qos: number = 0): boolean {
    const body: number[] = [];
    MqttClient.push(body, MqttClient.encodeString(topic));
    if (qos > 0) {
      const id: number = this.nextId();
      body.push(MqttClient.hi(id), MqttClient.lo(id));
    }
    MqttClient.push(body, MqttClient.utf8(payload));
    this.send(MqttClient.packet(qos > 0 ? 0x32 : 0x30, body));
    return this.stateValue === MqttState.Connected;
  }

  /* ---------------- 内部实现 ---------------- */

  private async send(bytes: number[]): Promise<void> {
    const tcp: socket.TCPSocket | null = this.tcp;
    if (tcp === null) {
      return;
    }
    const data: Uint8Array = new Uint8Array(bytes.length);
    for (let i: number = 0; i < bytes.length; i++) {
      data[i] = bytes[i];
    }
    try {
      const sendOptions: socket.TCPSendOptions = { data: data.buffer };
      await tcp.send(sendOptions);
    } catch (error) {
      Logger.error('MQTT send failed', error);
    }
  }

  private onData(chunk: ArrayBuffer): void {
    const view: Uint8Array = new Uint8Array(chunk);
    for (let i: number = 0; i < view.length; i++) {
      this.incoming.push(view[i]);
    }
    this.drainPackets();
  }

  /** 按 MQTT 固定头逐包切分，处理粘包/半包。 */
  private drainPackets(): void {
    while (this.incoming.length >= 2) {
      let multiplier: number = 1;
      let remaining: number = 0;
      let cursor: number = 1;
      let complete: boolean = false;
      while (cursor < this.incoming.length && cursor <= 4) {
        const byte: number = this.incoming[cursor];
        remaining += (byte & 0x7F) * multiplier;
        multiplier *= 128;
        cursor += 1;
        if ((byte & 0x80) === 0) {
          complete = true;
          break;
        }
      }
      if (!complete) {
        return;
      }
      const total: number = cursor + remaining;
      if (this.incoming.length < total) {
        return;
      }
      const header: number = this.incoming[0];
      const body: number[] = this.incoming.slice(cursor, total);
      this.incoming = this.incoming.slice(total);
      this.handlePacket(header, body);
    }
  }

  private handlePacket(header: number, body: number[]): void {
    const type: number = (header >> 4) & 0x0F;
    if (type === 2) {
      // CONNACK
      const code: number = body.length > 1 ? body[1] : 255;
      if (code === 0) {
        this.setState(MqttState.Connected, 'connected');
        this.startPing();
      } else {
        this.setState(MqttState.Failed, 'connack code ' + code.toString());
        this.closeQuietly();
      }
      return;
    }
    if (type === 3) {
      this.handlePublish(header, body);
      return;
    }
    // SUBACK / PINGRESP / 其他报文无需处理
  }

  private handlePublish(header: number, body: number[]): void {
    const qos: number = (header >> 1) & 0x03;
    if (body.length < 2) {
      return;
    }
    const topicLength: number = (body[0] << 8) | body[1];
    if (body.length < 2 + topicLength) {
      return;
    }
    const topicBytes: number[] = body.slice(2, 2 + topicLength);
    const topic: string = MqttClient.decodeUtf8(topicBytes);
    let cursor: number = 2 + topicLength;
    let packetId: number = 0;
    if (qos > 0) {
      if (body.length < cursor + 2) {
        return;
      }
      packetId = (body[cursor] << 8) | body[cursor + 1];
      cursor += 2;
    }
    const payload: string = MqttClient.decodeUtf8(body.slice(cursor));
    if (qos === 1 && packetId > 0) {
      this.send([0x40, 0x02, MqttClient.hi(packetId), MqttClient.lo(packetId)]);
    }
    this.onMessage(topic, payload);
  }

  private startPing(): void {
    this.stopPing();
    const interval: number = Math.max(15, this.options.keepAlive) * 1000;
    this.pingTimer = setInterval(() => {
      this.send([0xC0, 0x00]);
    }, interval);
  }

  private stopPing(): void {
    if (this.pingTimer >= 0) {
      clearInterval(this.pingTimer);
      this.pingTimer = -1;
    }
  }

  private closeQuietly(): void {
    const tcp: socket.TCPSocket | null = this.tcp;
    this.tcp = null;
    if (tcp !== null) {
      tcp.off('message');
      tcp.off('close');
      tcp.off('error');
      tcp.close().catch((error: BusinessError) => {
        Logger.error('Failed to close TCP socket', error);
      });
    }
    this.incoming = [];
  }

  private setState(state: MqttState, detail: string): void {
    this.stateValue = state;
    this.onState(state, detail);
  }

  private nextId(): number {
    this.outgoingId = this.outgoingId >= 65535 ? 1 : this.outgoingId + 1;
    return this.outgoingId;
  }

  /* ---------------- 报文编码 ---------------- */

  private static buildConnect(options: MqttOptions): number[] {
    const body: number[] = [];
    MqttClient.push(body, MqttClient.encodeString('MQTT'));
    body.push(4);
    let flags: number = 0x02;
    if (options.username.length > 0) {
      flags |= 0x80;
    }
    if (options.password.length > 0) {
      flags |= 0x40;
    }
    body.push(flags);
    body.push(MqttClient.hi(options.keepAlive), MqttClient.lo(options.keepAlive));
    MqttClient.push(body, MqttClient.encodeString(options.clientId));
    if (options.username.length > 0) {
      MqttClient.push(body, MqttClient.encodeString(options.username));
    }
    if (options.password.length > 0) {
      MqttClient.push(body, MqttClient.encodeString(options.password));
    }
    return MqttClient.packet(0x10, body);
  }

  private static packet(header: number, body: number[]): number[] {
    const out: number[] = [header];
    let length: number = body.length;
    do {
      let digit: number = length % 128;
      length = Math.floor(length / 128);
      if (length > 0) {
        digit = digit | 0x80;
      }
      out.push(digit);
    } while (length > 0);
    return out.concat(body);
  }

  private static encodeString(text: string): number[] {
    const bytes: number[] = MqttClient.utf8(text);
    const out: number[] = [MqttClient.hi(bytes.length), MqttClient.lo(bytes.length)];
    return out.concat(bytes);
  }

  private static hi(value: number): number {
    return (value >> 8) & 0xFF;
  }

  private static lo(value: number): number {
    return value & 0xFF;
  }

  private static push(target: number[], source: number[]): void {
    for (let i: number = 0; i < source.length; i++) {
      target.push(source[i]);
    }
  }

  /** 手动 UTF-8 编码，避免依赖 TextEncoder 的 API 差异。 */
  private static utf8(text: string): number[] {
    const out: number[] = [];
    for (let i: number = 0; i < text.length; i++) {
      let code: number = text.charCodeAt(i);
      if (code < 0x80) {
        out.push(code);
      } else if (code < 0x800) {
        out.push(0xC0 | (code >> 6), 0x80 | (code & 0x3F));
      } else if (code >= 0xD800 && code <= 0xDBFF && i + 1 < text.length) {
        const low: number = text.charCodeAt(i + 1);
        const point: number = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00);
        out.push(0xF0 | (point >> 18), 0x80 | ((point >> 12) & 0x3F),
          0x80 | ((point >> 6) & 0x3F), 0x80 | (point & 0x3F));
        i += 1;
      } else {
        out.push(0xE0 | (code >> 12), 0x80 | ((code >> 6) & 0x3F), 0x80 | (code & 0x3F));
      }
    }
    return out;
  }

  /** 手动 UTF-8 解码。 */
  private static decodeUtf8(bytes: number[]): string {
    let result: string = '';
    let i: number = 0;
    while (i < bytes.length) {
      const byte: number = bytes[i];
      if (byte < 0x80) {
        result += String.fromCharCode(byte);
        i += 1;
      } else if (byte >= 0xC0 && byte < 0xE0 && i + 1 < bytes.length) {
        result += String.fromCharCode(((byte & 0x1F) << 6) | (bytes[i + 1] & 0x3F));
        i += 2;
      } else if (byte >= 0xE0 && byte < 0xF0 && i + 2 < bytes.length) {
        result += String.fromCharCode(((byte & 0x0F) << 12) | ((bytes[i + 1] & 0x3F) << 6) |
          (bytes[i + 2] & 0x3F));
        i += 3;
      } else if (byte >= 0xF0 && i + 3 < bytes.length) {
        const point: number = ((byte & 0x07) << 18) | ((bytes[i + 1] & 0x3F) << 12) |
          ((bytes[i + 2] & 0x3F) << 6) | (bytes[i + 3] & 0x3F);
        const offset: number = point - 0x10000;
        result += String.fromCharCode(0xD800 + (offset >> 10), 0xDC00 + (offset & 0x3FF));
        i += 4;
      } else {
        i += 1;
      }
    }
    return result;
  }
}