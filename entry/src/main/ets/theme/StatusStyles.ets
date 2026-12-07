import { AlertLevel } from '../model/Alert';
import { NestStatus } from '../model/Nest';
import { ColorScheme } from './AppTheme';

/** 状态色组合。 */
export class StatusStyle {
  foreground: string = '';
  background: string = '';

  /**
   * 构造状态色。
   *
   * @param foreground 前景色
   * @param background 背景色
   */
  constructor(foreground: string, background: string) {
    this.foreground = foreground;
    this.background = background;
  }
}

/**
 * 机巢状态色。
 *
 * @param status 状态
 * @param scheme 色板
 * @returns 状态色
 */
export function statusStyleOf(status: NestStatus, scheme: ColorScheme): StatusStyle {
  if (status === NestStatus.Online) {
    return new StatusStyle(scheme.statusOnline, scheme.statusOnlineSoft);
  }
  if (status === NestStatus.Alarm) {
    return new StatusStyle(scheme.statusAlarm, scheme.statusAlarmSoft);
  }
  if (status === NestStatus.Charging) {
    return new StatusStyle(scheme.statusCharging, scheme.statusChargingSoft);
  }
  return new StatusStyle(scheme.statusOffline, scheme.statusOfflineSoft);
}

/**
 * 告警等级色。
 *
 * @param level 等级
 * @param scheme 色板
 * @returns 状态色
 */
export function alertLevelStyleOf(level: AlertLevel, scheme: ColorScheme): StatusStyle {
  if (level === AlertLevel.Critical) {
    return new StatusStyle(scheme.statusAlarm, scheme.statusAlarmSoft);
  }
  if (level === AlertLevel.Warning) {
    return new StatusStyle(scheme.statusCharging, scheme.statusChargingSoft);
  }
  return new StatusStyle(scheme.info, scheme.accentSoft);
}
