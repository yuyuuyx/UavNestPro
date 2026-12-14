import { AlertLevel, AlertRecord, AlertState, AlertType } from '../model/Alert';

/** 告警记录页的进入范围（由概览卡片决定）。 */
export enum AlertScope {
  All = 0,
  Today = 1,
  Critical = 2,
  Pending = 3,
  Done = 4
}

/** 星期的展示文案。 */
const WEEK_LABELS: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

/** 一天的毫秒数。 */
const DAY_MS: number = 24 * 60 * 60 * 1000;

/**
 * 今天 0 点的时间戳。
 *
 * @returns 本地时区今日起点
 */
export function todayStartTime(): number {
  const now: Date = new Date();
  return new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
}

/** 告警类型分布的一项。 */
export class AlertTypeSlice {
  label: string = '';
  count: number = 0;

  constructor(label: string, count: number) {
    this.label = label;
    this.count = count;
  }
}

/**
 * 告警概览统计。
 *
 * 概览页只读取这份快照，不再直接渲染记录列表；记录列表在独立的告警记录页。
 */
export class AlertStats {
  totalCount: number = 0;
  todayCount: number = 0;
  criticalCount: number = 0;
  pendingCount: number = 0;
  doneCount: number = 0;
  /** 最近 7 天每天的告警数量（从 6 天前到今天）。 */
  weekValues: number[] = [];
  /** 与 weekValues 对应的星期文案。 */
  weekLabels: string[] = [];
  /** 环境 / 安防 / 姿态 / 舱盖四类分布。 */
  typeSlices: AlertTypeSlice[] = [];

  /**
   * 从告警列表计算概览数据。
   *
   * @param alerts 告警快照
   * @returns 概览统计
   */
  static from(alerts: AlertRecord[]): AlertStats {
    const stats: AlertStats = new AlertStats();
    stats.totalCount = alerts.length;
    const today: number = todayStartTime();
    const week: number[] = [0, 0, 0, 0, 0, 0, 0];
    const labels: string[] = [];
    for (let index = 0; index < 7; index++) {
      const start: number = today - (6 - index) * DAY_MS;
      const end: number = start + DAY_MS;
      labels.push(WEEK_LABELS[new Date(start).getDay()]);
      for (const alert of alerts) {
        if (alert.time >= start && alert.time < end) {
          week[index] += 1;
        }
      }
    }
    stats.weekValues = week;
    stats.weekLabels = labels;

    let environment: number = 0;
    let security: number = 0;
    let attitude: number = 0;
    let lid: number = 0;
    let power: number = 0;
    for (const alert of alerts) {
      if (alert.time >= today) {
        stats.todayCount += 1;
      }
      if (alert.level === AlertLevel.Critical) {
        stats.criticalCount += 1;
      }
      if (alert.state === AlertState.Pending) {
        stats.pendingCount += 1;
      } else {
        stats.doneCount += 1;
      }
      if (alert.type === AlertType.Temperature || alert.type === AlertType.Smoke) {
        environment += 1;
      } else if (alert.type === AlertType.Water || alert.type === AlertType.Intrusion) {
        security += 1;
      } else if (alert.type === AlertType.Tilt) {
        attitude += 1;
      } else if (alert.type === AlertType.Battery) {
        power += 1;
      } else {
        lid += 1;
      }
    }
    stats.typeSlices = [
      new AlertTypeSlice('环境异常', environment),
      new AlertTypeSlice('安防异常', security),
      new AlertTypeSlice('姿态异常', attitude),
      new AlertTypeSlice('舱盖异常', lid),
      new AlertTypeSlice('电源异常', power)
    ];
    return stats;
  }
}