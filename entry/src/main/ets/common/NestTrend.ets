/**
 * 机巢趋势辅助计算。
 *
 * 地图卡、详情页环境监测卡与首页趋势共用：同一机巢的曲线种子稳定，
 * 曲线高低由该机巢的读数换算，保证不同机巢 / 不同指标的走势有区分。
 */

/**
 * 由机巢 ID 生成稳定的弧度种子。
 *
 * @param nestId 机巢 ID
 * @returns 弧度种子
 */
export function nestSeed(nestId: string): number {
  let hash: number = 0;
  for (let i = 0; i < nestId.length; i++) {
    hash = (hash * 31 + nestId.charCodeAt(i)) % 997;
  }
  return (hash % 628) / 100;
}

/**
 * 把读数换算为曲线基线，让曲线高低与该机巢的实际数值对应。
 *
 * @param value 读数
 * @param max 量程上限
 * @returns 0.12—0.88 的基线
 */
export function metricLevel(value: number | null, max: number): number {
  if (value === null) {
    return 0.35;
  }
  return Math.max(0.12, Math.min(0.88, value / max));
}