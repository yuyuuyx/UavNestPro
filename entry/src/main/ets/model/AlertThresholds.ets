/** 告警阈值设置。 */
export class AlertThresholds {
  /** 温度上限（℃）。 */
  tempHigh: number = 40;
  /** 烟雾浓度上限。 */
  smokeLimit: number = 50;
  /** 倾角上限（°）。 */
  tiltLimit: number = 15;
  /** 低电量阈值（%）。 */
  batteryLow: number = 20;

  clone(): AlertThresholds {
    const copy: AlertThresholds = new AlertThresholds();
    copy.tempHigh = this.tempHigh;
    copy.smokeLimit = this.smokeLimit;
    copy.tiltLimit = this.tiltLimit;
    copy.batteryLow = this.batteryLow;
    return copy;
  }
}