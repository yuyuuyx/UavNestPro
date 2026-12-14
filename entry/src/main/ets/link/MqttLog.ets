/** 一条 MQTT 实时日志。 */
export class MqttLogEntry {
  /** 发生时间戳。 */
  time: number = 0;
  /** 事件标签：连接 / 接收 / 发送 / 断开 / 失败。 */
  tag: string = '';
  /** 主题或地址。 */
  topic: string = '';
  /** 摘要内容。 */
  detail: string = '';

  /**
   * 复制日志，避免列表引用被外部修改。
   *
   * @returns 新日志对象
   */
  clone(): MqttLogEntry {
    const copy: MqttLogEntry = new MqttLogEntry();
    copy.time = this.time;
    copy.tag = this.tag;
    copy.topic = this.topic;
    copy.detail = this.detail;
    return copy;
  }
}