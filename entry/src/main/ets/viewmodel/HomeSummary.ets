import { AlertRecord, AlertState } from '../model/Alert';
import { Nest, NestStatus } from '../model/Nest';

/** 首页概览统计。 */
export class HomeSummary {
  total: number = 0;
  online: number = 0;
  alarm: number = 0;
  charging: number = 0;
  offline: number = 0;
  pendingAlerts: number = 0;
  averageTemperature: string = '--';
  averageHumidity: string = '--';
  averageIlluminance: string = '--';

  /**
   * 从机巢与告警快照计算概览。
   *
   * @param nests 机巢列表
   * @param alerts 告警列表
   * @returns 概览
   */
  static from(nests: Nest[], alerts: AlertRecord[]): HomeSummary {
    const summary: HomeSummary = new HomeSummary();
    summary.total = nests.length;
    let temperatureSum: number = 0;
    let temperatureCount: number = 0;
    let humiditySum: number = 0;
    let humidityCount: number = 0;
    let illuminanceSum: number = 0;
    let illuminanceCount: number = 0;
    for (const nest of nests) {
      if (nest.status === NestStatus.Online) {
        summary.online += 1;
      } else if (nest.status === NestStatus.Alarm) {
        summary.alarm += 1;
      } else if (nest.status === NestStatus.Charging) {
        summary.charging += 1;
      } else {
        summary.offline += 1;
      }
      if (nest.temperature !== null) {
        temperatureSum += nest.temperature;
        temperatureCount += 1;
      }
      if (nest.humidity !== null) {
        humiditySum += nest.humidity;
        humidityCount += 1;
      }
      if (nest.illuminance !== null) {
        illuminanceSum += nest.illuminance;
        illuminanceCount += 1;
      }
    }
    for (const alert of alerts) {
      if (alert.state === AlertState.Pending) {
        summary.pendingAlerts += 1;
      }
    }
    summary.averageTemperature = temperatureCount === 0 ? '--' : (temperatureSum / temperatureCount).toFixed(1);
    summary.averageHumidity = humidityCount === 0 ? '--' : Math.round(humiditySum / humidityCount).toString();
    summary.averageIlluminance = illuminanceCount === 0 ? '--' :
      Math.round(illuminanceSum / illuminanceCount).toString();
    return summary;
  }
}
