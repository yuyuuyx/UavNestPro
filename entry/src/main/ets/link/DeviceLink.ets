import { Logger } from '../common/Logger';
import { MqttClient, MqttOptions, MqttState } from './MqttClient';

/** 设备接入配置。 */
export class LinkConfig {
  /** EMQX 地址（IP 或域名）。 */
  host: string = '';
  /** MQTT 端口。 */
  port: number = 1883;
  /** 用户名，可空。 */
  username: string = '';
  /** 密码，可空。 */
  password: string = '';
  /** 设备 ID，用于拼接主题。 */
  deviceId: string = '';
  /** 启动时自动连接。 */
  autoConnect: boolean = true;

  /**
   * 配置是否完整到可以尝试连接。
   *
   * @returns 是否可用
   */
  isUsable(): boolean {
    return this.host.trim().length > 0 && this.port > 0 && this.deviceId.trim().length > 0;
  }

  /**
   * 复制配置。
   *
   * @returns 新配置
   */
  clone(): LinkConfig {
    const copy: LinkConfig = new LinkConfig();
    copy.host = this.host;
    copy.port = this.port;
    copy.username = this.username;
    copy.password = this.password;
    copy.deviceId = this.deviceId;
    copy.autoConnect = this.autoConnect;
    return copy;
  }
}

/**
 * 一次属性上报的解析结果。
 *
 * 数值型字段用 NaN 表示设备未上报，开关量用 -1 表示未知，避免用默认值填充造成误判。
 */
export class TelemetrySnapshot {
  temperature: number = Number.NaN;
  humidity: number = Number.NaN;
  illuminance: number = Number.NaN;
  /** 烟雾浓度，量纲与固件一致（默认 0—1）。 */
  smoke: number = Number.NaN;
  /** 水浸：1 报警，0 正常，-1 未知。 */
  waterLeak: number = -1;
  /** 门磁：1 打开，0 闭合，-1 未知。 */
  doorMagnet: number = -1;
  /** 人体红外：1 有人，0 无人，-1 未知。 */
  pir: number = -1;
  /** 六轴倾角（度）。 */
  tiltX: number = Number.NaN;
  tiltY: number = Number.NaN;
  tiltZ: number = Number.NaN;
  /** 舱盖：1 开启，0 关闭，-1 未知。 */
  lidOpen: number = -1;
  /** 充电：1 充电中，0 空闲，-1 未知。 */
  charging: number = -1;
  /** 运行模式：auto / manual / 空串未知。 */
  mode: string = '';
  /** 设备时间戳（毫秒），缺失时用本地接收时间。 */
  timestamp: number = 0;
  /** 实际上报的设备 ID（从主题解析），用于自动发现设备。 */
  deviceId: string = '';
  /** 设备自身编码（code / device_code / serial_number），用于同步 01 的设备编码。 */
  deviceCode: string = '';
}

/** 设备上报告警事件。 */
export class DeviceEvent {
  /** over_temp / smoke / water_leak / tilt / intrusion 等。 */
  type: string = '';
  /** critical / warning / info。 */
  level: string = '';
  value: number = 0;
  threshold: number = 0;
  time: number = 0;
  /** 实际上报的设备 ID（从主题解析）。 */
  deviceId: string = '';
}

/**
 * 设备接入：主题订阅、物模型解析、指令下发与断线重连。
 *
 * 主题约定（与 RK2206 南向固件一致）：
 * - park/eu/iot2401/group00/{deviceId}/properties/report  属性上报
 * - park/eu/iot2401/group00/{deviceId}/event/report       事件/告警上报
 * - park/eu/iot2401/group00/{deviceId}/cmd                控制指令
 * - park/eu/iot2401/group00/{deviceId}/cmd/reply          指令回执
 * - park/eu/iot2401/group00/{deviceId}/status             在线状态
 */
export class DeviceLink {
  /** 主题根，必须与固件 park/eu/iot2401/group00 一致。 */
  static readonly TOPIC_ROOT: string = 'park/eu/iot2401/group00';
  private readonly client: MqttClient = new MqttClient();
  private config: LinkConfig = new LinkConfig();
  private retryTimer: number = -1;
  private retryDelay: number = 1000;
  private manuallyClosed: boolean = false;

  /** 收到属性上报。 */
  onTelemetry: (snapshot: TelemetrySnapshot) => void = () => {
  };

  /** 收到告警事件。 */
  onEvent: (event: DeviceEvent) => void = () => {
  };

  /** 连接状态变化。 */
  onState: (state: MqttState, detail: string) => void = () => {
  };

  /** MQTT 实时收发日志：direction 为「接收」或「发送」。 */
  onTraffic: (direction: string, topic: string, payload: string) => void = () => {
  };

  constructor() {
    this.client.onMessage = (topic: string, payload: string) => this.handleMessage(topic, payload);
    this.client.onState = (state: MqttState, detail: string) => {
      if (state === MqttState.Connected) {
        this.retryDelay = 1000;
        this.subscribeAll();
      }
      this.onState(state, detail);
      if (state === MqttState.Disconnected || state === MqttState.Failed) {
        this.scheduleReconnect();
      }
    };
  }

  /**
   * 当前状态。
   *
   * @returns 状态
   */
  getState(): MqttState {
    return this.client.getState();
  }

  /**
   * 当前配置。
   *
   * @returns 配置副本
   */
  getConfig(): LinkConfig {
    return this.config.clone();
  }

  /**
   * 连接设备。
   *
   * @param config 配置
   * @returns 是否已发起连接
   */
  async connect(config: LinkConfig): Promise<boolean> {
    this.config = config.clone();
    this.manuallyClosed = false;
    this.retryDelay = 1000;
    this.clearRetry();
    if (!this.config.isUsable()) {
      this.onState(MqttState.Idle, '请先填写地址与设备 ID');
      return false;
    }
    const options: MqttOptions = new MqttOptions();
    options.host = this.config.host.trim();
    options.port = this.config.port;
    options.username = this.config.username;
    options.password = this.config.password;
    options.clientId = 'uavnest-' + this.config.deviceId + '-' + Math.floor(Math.random() * 10000).toString();
    options.keepAlive = 60;
    return this.client.connect(options);
  }

  /** 主动断开，不再自动重连。 */
  disconnect(): void {
    this.manuallyClosed = true;
    this.clearRetry();
    this.client.disconnect();
  }

  /**
   * 采纳实际发现的设备 ID。
   *
   * 开发板上报的设备 ID 与手填配置不一致时，以设备为准刷新配置，
   * 后续指令才会发到实际主题上。
   *
   * @param deviceId 主题里解析出的设备 ID
   */
  adoptDeviceId(deviceId: string): void {
    const id: string = deviceId.trim();
    if (id.length === 0 || id === this.config.deviceId) {
      return;
    }
    this.config.deviceId = id;
    this.subscribeAll();
  }

  /**
   * 下发控制指令。
   *
   * @param command open_door / close_door / start_charge / stop_charge / emergency_stop / set_mode
   * @param params 追加参数（如 mode）
   * @returns 请求 ID；未连接时返回空串
   */
  publishCommand(command: string, params: string = ''): string {
    if (this.client.getState() !== MqttState.Connected) {
      return '';
    }
    const requestId: string = 'CMD-' + Date.now().toString().slice(-6);
    const payload: string = '{"cmd":"' + command + '","data":"' + params + '","id":"' + requestId + '"}';
    this.client.publish(this.topic('cmd'), payload, 1);
    this.onTraffic('发送', this.topic('cmd'), payload);
    return requestId;
  }

  /**
   * 下发阈值配置。
   *
   * @param payload JSON 文本
   * @returns 请求 ID；未连接时返回空串
   */
  publishConfig(payload: string): string {
    if (this.client.getState() !== MqttState.Connected) {
      return '';
    }
    const requestId: string = 'CFG-' + Date.now().toString().slice(-6);
    this.client.publish(this.topic('auto/config'), payload, 1);
    this.onTraffic('发送', this.topic('auto/config'), payload);
    return requestId;
  }

  /**
   * 发布一条模拟属性上报，用于在没有开发板时自测链路。
   *
   * 主题与设备一致，App 订阅后会收到自己发出的报文，从而走完解析→入库→界面刷新全链路。
   *
   * @returns 是否成功发出
   */
  publishSampleTelemetry(): boolean {
    if (this.client.getState() !== MqttState.Connected) {
      return false;
    }
    const payload: string = '{' +
      '"device_id":"' + this.config.deviceId.trim() + '",' +
      '"timestamp":' + Date.now().toString() + ',' +
      '"temperature":43.6,"humidity":58,"illumination":320,"gas":78,' +
      '"water_leak":false,"tilt":21.5,' +
      '"lid_open":false,"human":false,"charge_status":"charging","mode":"auto"' +
      '}';
    const sent: boolean = this.client.publish(this.topic('properties/report'), payload, 0);
    if (sent) {
      this.onTraffic('发送', this.topic('properties/report'), payload);
    }
    return sent;
  }

  /* ---------------- 内部实现 ---------------- */

  private topic(suffix: string): string {
    return DeviceLink.TOPIC_ROOT + '/' + this.config.deviceId.trim() + '/' + suffix;
  }

  private subscribeAll(): void {
    this.client.subscribe(this.topic('properties/report'));
    this.client.subscribe(this.topic('event/report'));
    this.client.subscribe(this.topic('cmd/reply'));
    // 通配订阅：开发板实际设备 ID 与配置不一致时也能自动发现
    this.client.subscribe(DeviceLink.TOPIC_ROOT + '/+/properties/report');
    this.client.subscribe(DeviceLink.TOPIC_ROOT + '/+/event/report');
  }

  private scheduleReconnect(): void {
    if (this.manuallyClosed || !this.config.isUsable()) {
      return;
    }
    this.clearRetry();
    const delay: number = this.retryDelay;
    this.retryDelay = Math.min(this.retryDelay * 2, 30000);
    this.retryTimer = setTimeout(() => {
      this.retryTimer = -1;
      Logger.info('MQTT reconnect attempt');
      this.connect(this.config);
    }, delay);
  }

  private clearRetry(): void {
    if (this.retryTimer >= 0) {
      clearTimeout(this.retryTimer);
      this.retryTimer = -1;
    }
  }

  private handleMessage(topic: string, payload: string): void {
    this.onTraffic('接收', topic, payload);
    if (topic.endsWith('properties/report')) {
      const snapshot: TelemetrySnapshot | null = DeviceLink.parseTelemetry(payload);
      if (snapshot !== null) {
        snapshot.deviceId = DeviceLink.deviceIdOf(topic);
        this.onTelemetry(snapshot);
      }
      return;
    }
    if (topic.endsWith('event/report')) {
      const event: DeviceEvent | null = DeviceLink.parseEvent(payload);
      if (event !== null) {
        event.deviceId = DeviceLink.deviceIdOf(topic);
        this.onEvent(event);
      }
    }
  }

  /**
   * 从主题里取出设备 ID，例如
   * park/eu/iot2401/group00/point_74C83813/properties/report → point_74C83813。
   *
   * @param topic 主题
   * @returns 设备 ID；格式不符时为空串
   */
  private static deviceIdOf(topic: string): string {
    const parts: string[] = topic.split('/');
    return parts.length >= 3 ? parts[parts.length - 3] : '';
  }

  /**
   * 解析属性上报报文。
   *
   * 固件字段名在不同版本间可能有差异，这里对常见别名做兼容，缺失字段保留为未知。
   *
   * @param payload JSON 文本
   * @returns 解析结果；解析失败返回 null
   */
  static parseTelemetry(payload: string): TelemetrySnapshot | null {
    try {
      const raw: Record<string, Object> = JSON.parse(payload) as Record<string, Object>;
      const snapshot: TelemetrySnapshot = new TelemetrySnapshot();
      snapshot.temperature = DeviceLink.pickNumber(raw, ['temperature', 'temp', 'temp_c']);
      snapshot.humidity = DeviceLink.pickNumber(raw, ['humidity', 'hum', 'rh']);
      snapshot.illuminance = DeviceLink.pickNumber(raw, ['illuminance', 'illumination', 'lux', 'light']);
      snapshot.smoke = DeviceLink.pickNumber(raw, ['smoke', 'gas', 'smoke_value']);
      snapshot.tiltX = DeviceLink.pickNumber(raw, ['tilt', 'tilt_x', 'tiltX', 'angle_x', 'angleX', 'ax']);
      snapshot.tiltY = DeviceLink.pickNumber(raw, ['tilt_y', 'tiltY', 'angle_y', 'angleY', 'ay']);
      snapshot.tiltZ = DeviceLink.pickNumber(raw, ['tilt_z', 'tiltZ', 'angle_z', 'angleZ', 'az']);
      snapshot.waterLeak = DeviceLink.pickSwitch(raw, ['water_leak', 'waterLeak', 'water']);
      snapshot.doorMagnet = DeviceLink.pickSwitch(raw, ['door_magnet', 'doorMagnet', 'door', 'lid']);
      snapshot.pir = DeviceLink.pickSwitch(raw, ['pir', 'human', 'intrusion', 'body']);
      snapshot.charging = DeviceLink.pickSwitch(raw, ['charging', 'charge', 'charge_status']);
      snapshot.lidOpen = DeviceLink.pickSwitch(raw, ['lid_open', 'lid', 'cover']);
      const mode: string = DeviceLink.pickText(raw, ['mode', 'work_mode']);
      snapshot.mode = mode.length > 0 ? mode.toLowerCase() : '';
      snapshot.deviceCode = DeviceLink.pickText(raw,
        ['code', 'device_code', 'deviceCode', 'serial', 'serial_number', 'device_sn']);
      const ts: number = DeviceLink.pickNumber(raw, ['timestamp', 'ts', 'time']);
      snapshot.timestamp = DeviceLink.normalizeTime(ts);
      return snapshot;
    } catch (error) {
      Logger.error('Failed to parse telemetry', error);
      return null;
    }
  }

  /**
   * 解析告警事件报文。
   *
   * @param payload JSON 文本
   * @returns 事件；解析失败返回 null
   */
  static parseEvent(payload: string): DeviceEvent | null {
    try {
      const raw: Record<string, Object> = JSON.parse(payload) as Record<string, Object>;
      const event: DeviceEvent = new DeviceEvent();
      event.type = DeviceLink.pickText(raw, ['type', 'event', 'eventType']);
      event.level = DeviceLink.pickText(raw, ['level', 'severity']).toLowerCase();
      const value: number = DeviceLink.pickNumber(raw, ['value', 'current']);
      event.value = Number.isNaN(value) ? 0 : value;
      const threshold: number = DeviceLink.pickNumber(raw, ['threshold', 'limit']);
      event.threshold = Number.isNaN(threshold) ? 0 : threshold;
      const ts: number = DeviceLink.pickNumber(raw, ['time', 'timestamp', 'ts']);
      event.time = DeviceLink.normalizeTime(ts);
      return event.type.length === 0 ? null : event;
    } catch (error) {
      Logger.error('Failed to parse event', error);
      return null;
    }
  }

  /**
   * 归一化设备时间戳。
   *
   * 固件可能上报秒级时间、开机计时甚至 0；早于 2001 年的时间一律视为不可信，
   * 返回 0，由上层改用本地接收时间，避免出现 1970 年与“数据永不更新”的假象。
   *
   * @param raw 原始时间戳
   * @returns 毫秒时间戳；不可信时为 0
   */
  private static normalizeTime(raw: number): number {
    if (Number.isNaN(raw) || raw <= 0) {
      return 0;
    }
    const millis: number = raw < 1e11 ? raw * 1000 : raw;
    return millis < 978307200000 ? 0 : millis;
  }

  private static pickNumber(raw: Record<string, Object>, keys: string[]): number {
    for (const key of keys) {
      const value: Object = raw[key];
      if (typeof value === 'number') {
        return value as number;
      }
      if (typeof value === 'string') {
        const parsed: number = Number.parseFloat(value as string);
        if (!Number.isNaN(parsed)) {
          return parsed;
        }
      }
    }
    return Number.NaN;
  }

  private static pickSwitch(raw: Record<string, Object>, keys: string[]): number {
    for (const key of keys) {
      const value: Object = raw[key];
      if (typeof value === 'boolean') {
        return value ? 1 : 0;
      }
      if (typeof value === 'number') {
        return (value as number) > 0 ? 1 : 0;
      }
      if (typeof value === 'string') {
        const text: string = (value as string).toLowerCase();
        if (text === 'true' || text === 'on' || text === 'open' || text === 'alarm' || text === '1'
          || text === 'charging' || text === 'alarm_on') {
          return 1;
        }
        if (text === 'false' || text === 'off' || text === 'closed' || text === 'normal' || text === '0'
          || text === 'idle' || text === 'alarm_off') {
          return 0;
        }
      }
    }
    return -1;
  }

  private static pickText(raw: Record<string, Object>, keys: string[]): string {
    for (const key of keys) {
      const value: Object = raw[key];
      if (typeof value === 'string') {
        return value as string;
      }
    }
    return '';
  }
}