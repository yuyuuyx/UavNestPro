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
 * 格式化为 HH:mm。
 *
 * @param timestamp 毫秒时间戳
 * @returns 时间文本
 */
export function formatHourMinute(timestamp: number): string {
  if (timestamp <= 0) {
    return '--:--';
  }
  const date: Date = new Date(timestamp);
  return padTwo(date.getHours()) + ':' + padTwo(date.getMinutes());
}

/**
 * 格式化为 HH:mm:ss。
 *
 * @param timestamp 毫秒时间戳
 * @returns 时间文本
 */
export function formatClock(timestamp: number): string {
  if (timestamp <= 0) {
    return '--:--:--';
  }
  const date: Date = new Date(timestamp);
  return padTwo(date.getHours()) + ':' + padTwo(date.getMinutes()) + ':' + padTwo(date.getSeconds());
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
    return '刚刚';
  }
  if (difference < 3600000) {
    return Math.floor(difference / 60000).toString() + ' 分钟前';
  }
  if (difference < 86400000) {
    return Math.floor(difference / 3600000).toString() + ' 小时前';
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
    return '在线';
  }
  if (status === NestStatus.Alarm) {
    return '告警';
  }
  if (status === NestStatus.Charging) {
    return '充电中';
  }
  return '离线';
}

/**
 * 工作模式文案。
 *
 * @param mode 工作模式
 * @returns 文案
 */
export function workModeText(mode: WorkMode): string {
  return mode === WorkMode.Manual ? '手动控制' : '自动巡检';
}

/**
 * 舱盖状态文案。
 *
 * @param lid 舱盖状态
 * @returns 文案
 */
export function lidText(lid: LidState): string {
  return lid === LidState.Open ? '开启' : '关闭';
}

/**
 * 充电状态文案。
 *
 * @param charging 充电状态
 * @returns 文案
 */
export function chargingText(charging: ChargingState): string {
  return charging === ChargingState.Charging ? '充电中' : '空闲';
}

/**
 * 告警等级文案。
 *
 * @param level 等级
 * @returns 文案
 */
export function alertLevelText(level: AlertLevel): string {
  if (level === AlertLevel.Critical) {
    return '严重';
  }
  if (level === AlertLevel.Warning) {
    return '警告';
  }
  return '提示';
}

/**
 * 告警类型文案。
 *
 * @param type 类型
 * @returns 文案
 */
export function alertTypeText(type: AlertType): string {
  if (type === AlertType.Temperature) {
    return '温度告警';
  }
  if (type === AlertType.Smoke) {
    return '烟雾告警';
  }
  if (type === AlertType.Water) {
    return '水浸告警';
  }
  if (type === AlertType.Tilt) {
    return '倾角告警';
  }
  if (type === AlertType.Intrusion) {
    return '人体入侵告警';
  }
  if (type === AlertType.Battery) {
    return '低电量告警';
  }
  return '舱盖未关告警';
}

/**
 * 角色文案。
 *
 * @param role 角色
 * @returns 文案
 */
export function roleText(role: UserRole): string {
  if (role === UserRole.Admin) {
    return '管理员';
  }
  if (role === UserRole.Operator) {
    return '操作员';
  }
  return '访客';
}

/**
 * 指令文案。
 *
 * @param command 指令标识
 * @returns 文案
 */
export function commandText(command: string): string {
  if (command === 'openLid') {
    return '开舱';
  }
  if (command === 'closeLid') {
    return '关舱';
  }
  if (command === 'startCharging') {
    return '开始充电';
  }
  if (command === 'stopCharging') {
    return '停止充电';
  }
  if (command === 'takeoff') {
    return '起飞';
  }
  if (command === 'land') {
    return '降落';
  }
  return '急停';
}