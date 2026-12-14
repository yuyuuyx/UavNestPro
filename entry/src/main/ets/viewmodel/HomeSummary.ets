import { AlertRecord, AlertState } from '../model/Alert';
import { Nest, NestStatus } from '../model/Nest';

/**
 * 首页概览统计。
 *
 * 环境平均值只统计在线（非离线）机巢，避免离线设备最后上报的旧读数拉偏均值。
 */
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
  averageSmoke: string = '--';
  averageBattery: string = '--';
  /** 数值形式的平均值，供趋势图使用；没有数据时为 0。 */
  averageTemperatureValue: number = 0;
  averageHumidityValue: number = 0;
  averageIlluminanceValue: number = 0;
  averageSmokeValue: number = 0;
  averageBatteryValue: number = 0;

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
    let smokeSum: number = 0;
    let smokeCount: number = 0;
    let batterySum: number = 0;
    let batteryCount: number = 0;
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
      // 离线设备的读数是最后一次上报的旧值，不参与环境均值。
      if (nest.status === NestStatus.Offline) {
        continue;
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
      if (nest.smoke !== null) {
        smokeSum += nest.smoke;
        smokeCount += 1;
      }
      if (nest.battery !== null) {
        batterySum += nest.battery;
        batteryCount += 1;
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
    summary.averageSmoke = smokeCount === 0 ? '--' : Math.round(smokeSum / smokeCount).toString();
    summary.averageBattery = batteryCount === 0 ? '--' : Math.round(batterySum / batteryCount).toString();
    summary.averageTemperatureValue = temperatureCount === 0 ? 0 : temperatureSum / temperatureCount;
    summary.averageHumidityValue = humidityCount === 0 ? 0 : humiditySum / humidityCount;
    summary.averageIlluminanceValue = illuminanceCount === 0 ? 0 : illuminanceSum / illuminanceCount;
    summary.averageSmokeValue = smokeCount === 0 ? 0 : smokeSum / smokeCount;
    summary.averageBatteryValue = batteryCount === 0 ? 0 : batterySum / batteryCount;
    return summary;
  }
}
