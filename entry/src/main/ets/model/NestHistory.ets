/** 机巢环境历史中的一个采样点。 */
export class HistoryPoint {
  /** 采样桶起始时间（毫秒）。 */
  time: number = 0;
  /** 温度。 */
  temperature: number = 0;
  /** 湿度。 */
  humidity: number = 0;
  /** 光照。 */
  illuminance: number = 0;
  /** 烟雾浓度。 */
  smoke: number = 0;
  /** 电量。 */
  battery: number = 0;

  clone(): HistoryPoint {
    const copy: HistoryPoint = new HistoryPoint();
    copy.time = this.time;
    copy.temperature = this.temperature;
    copy.humidity = this.humidity;
    copy.illuminance = this.illuminance;
    copy.smoke = this.smoke;
    copy.battery = this.battery;
    return copy;
  }
}