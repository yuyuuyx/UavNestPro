import { AppStrings } from '../localization/AppStrings';
import { TextId } from '../localization/TextId';
import { AlertLevel, AlertType } from '../model/Alert';
import { ChargingState, LidState, NestStatus, WorkMode } from '../model/Nest';
import { UserRole } from '../model/User';

function padTwo(value: number): string {
  return value < 10 ? '0' + value.toString() : value.toString();
}

/**
 * 格式化为 yyyy-MM-dd HH:mm。
 *
 * @param timestamp 毫秒时间戳
 * @returns 时间文本
 */
export function formatDateTime(timestamp: number): string {
  if (timestamp <= 0) {
    return '--';
  }
  const date: Date = new Date(timestamp);
  return date.getFullYear().toString() + '-' + padTwo(date.getMonth() + 1) + '-' + padTwo(date.getDate()) +
    ' ' + padTwo(date.getHours()) + ':' + padTwo(date.getMinutes());
}

/**
 * 格式化相对时间。
 *
 * @param timestamp 毫秒时间戳
 * @returns 刚刚 / N 分钟前 / N 小时前 / 具体时间
 */
export function formatRelativeTime(timestamp: number): string {
  if (timestamp <= 0) {
    return '--';
  }
  const difference: number = Date.now() - timestamp;
  if (difference < 60000) {
    return AppStrings.text(TextId.TimeJustNow);
  }
  if (difference < 3600000) {
    return AppStrings.format(TextId.TimeMinutesAgo, Math.floor(difference / 60000).toString());
  }
  if (difference < 86400000) {
    return AppStrings.format(TextId.TimeHoursAgo, Math.floor(difference / 3600000).toString());
  }
  return formatDateTime(timestamp);
}

/**
 * 格式化传感器读数。
 *
 * @param value 读数，null 表示未上报
 * @param digits 小数位数
 * @returns 读数文本
 */
export function formatReading(value: number | null, digits: number = 0): string {
  if (value === null) {
    return '--';
  }
  return digits > 0 ? value.toFixed(digits) : Math.round(value).toString();
}

/**
 * 格式化经纬度。
 *
 * @param value 坐标值
 * @returns 四位小数文本
 */
export function formatCoordinate(value: number): string {
  return value.toFixed(4);
}

/**
 * 格式化电量。
 *
 * @param battery 电量百分比，null 表示未上报
 * @returns 例如 68%
 */
export function formatBattery(battery: number | null): string {
  return battery === null ? '--' : Math.round(battery).toString() + '%';
}

/**
 * 机巢状态文案。
 *
 * @param status 状态
 * @returns 文案
 */
export function statusText(status: NestStatus): string {
  if (status === NestStatus.Online) {
    return AppStrings.text(TextId.StatusOnline);
  }
  if (status === NestStatus.Alarm) {
    return AppStrings.text(TextId.StatusAlarm);
  }
  if (status === NestStatus.Charging) {
    return AppStrings.text(TextId.StatusCharging);
  }
  return AppStrings.text(TextId.StatusOffline);
}

/**
 * 工作模式文案。
 *
 * @param mode 工作模式
 * @returns 文案
 */
export function workModeText(mode: WorkMode): string {
  return AppStrings.text(mode === WorkMode.Manual ? TextId.ModeManual : TextId.ModeAuto);
}

/**
 * 舱盖状态文案。
 *
 * @param lid 舱盖状态
 * @returns 文案
 */
export function lidText(lid: LidState): string {
  return AppStrings.text(lid === LidState.Open ? TextId.LidOpen : TextId.LidClosed);
}

/**
 * 充电状态文案。
 *
 * @param charging 充电状态
 * @returns 文案
 */
export function chargingText(charging: ChargingState): string {
  return AppStrings.text(charging === ChargingState.Charging ? TextId.ChargingActive : TextId.ChargingIdle);
}

/**
 * 告警等级文案。
 *
 * @param level 等级
 * @returns 文案
 */
export function alertLevelText(level: AlertLevel): string {
  if (level === AlertLevel.Critical) {
    return AppStrings.text(TextId.LevelCritical);
  }
  if (level === AlertLevel.Warning) {
    return AppStrings.text(TextId.LevelWarning);
  }
  return AppStrings.text(TextId.LevelInfo);
}

/**
 * 告警类型文案。
 *
 * @param type 类型
 * @returns 文案
 */
export function alertTypeText(type: AlertType): string {
  if (type === AlertType.Temperature) {
    return AppStrings.text(TextId.AlertTypeTemperature);
  }
  if (type === AlertType.Smoke) {
    return AppStrings.text(TextId.AlertTypeSmoke);
  }
  if (type === AlertType.Water) {
    return AppStrings.text(TextId.AlertTypeWater);
  }
  if (type === AlertType.Tilt) {
    return AppStrings.text(TextId.AlertTypeTilt);
  }
  if (type === AlertType.Intrusion) {
    return AppStrings.text(TextId.AlertTypeIntrusion);
  }
  return AppStrings.text(TextId.AlertTypeLidTimeout);
}

/**
 * 角色文案。
 *
 * @param role 角色
 * @returns 文案
 */
export function roleText(role: UserRole): string {
  return AppStrings.text(role === UserRole.Admin ? TextId.RoleAdmin : TextId.RoleUser);
}

/**
 * 指令文案。
 *
 * @param command 指令标识
 * @returns 文案
 */
export function commandText(command: string): string {
  if (command === 'openLid') {
    return AppStrings.text(TextId.CommandOpenLid);
  }
  if (command === 'closeLid') {
    return AppStrings.text(TextId.CommandCloseLid);
  }
  if (command === 'startCharging') {
    return AppStrings.text(TextId.CommandStartCharging);
  }
  if (command === 'stopCharging') {
    return AppStrings.text(TextId.CommandStopCharging);
  }
  return AppStrings.text(TextId.CommandEmergencyStop);
}