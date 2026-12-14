import { HistoryPoint } from '../model/NestHistory';
import { Nest } from '../model/Nest';
import { nestSeed } from '../common/NestTrend';

/** 24 小时环境趋势中的一个采样点。 */
export class EnvPoint {
  time: number = 0;
  temperature: number = 0;
  humidity: number = 0;
  illuminance: number = 0;
  smoke: number = 0;
  battery: number = 0;
}

/**
 * 环境趋势数据。
 *
 * 01 有开发板上报时会使用最近 24 小时的真实采样桶；其余机巢没有历史遥测，
 * 以自身当前读数为均值、叠加按机巢 ID 区分的确定性扰动生成 24 小时曲线，
 * 保证不同机巢的曲线形状和数值都对应自己。
 */
export class EnvHistory {
  /** 趋势时长（小时）。 */
  static readonly HOURS: number = 24;
  /** 采样间隔：30 分钟。 */
  static readonly INTERVAL_MS: number = 30 * 60 * 1000;
  /** 24 小时内的采样段数（共 49 个点）。 */
  static readonly SEGMENTS: number = 48;

  /**
   * 生成最近 24 小时的环境趋势。
   *
   * 传入 null 表示未上报，使用该指标的兜底值；0 是有效读数，不再当作缺省。
   *
   * @param temperature 温度
   * @param humidity 湿度
   * @param illuminance 光照
   * @param smoke 烟雾浓度
   * @param battery 电量
   * @param seedSalt 机巢专属种子偏移，保证不同机巢曲线不同
   * @returns 按时间升序排列的采样点
   */
  static points(temperature: number | null, humidity: number | null, illuminance: number | null,
    smoke: number | null, battery: number | null, seedSalt: number = 0): EnvPoint[] {
    const baseTemperature: number = temperature === null ? 26 : temperature;
    const baseHumidity: number = humidity === null ? 52 : humidity;
    const baseIlluminance: number = illuminance === null ? 420 : illuminance;
    const baseSmoke: number = smoke === null ? 20 : smoke;
    const baseBattery: number = battery === null ? 80 : battery;

    const end: number = Math.floor(Date.now() / EnvHistory.INTERVAL_MS) * EnvHistory.INTERVAL_MS;
    const start: number = end - EnvHistory.HOURS * 60 * 60 * 1000;
    const seed: number = Math.floor(end / (24 * 60 * 60 * 1000)) % 997 + seedSalt;

    const temperatures: number[] = [];
    const humidities: number[] = [];
    const illuminances: number[] = [];
    const smokes: number[] = [];
    const batteries: number[] = [];
    const times: number[] = [];

    for (let i = 0; i <= EnvHistory.SEGMENTS; i++) {
      const time: number = start + i * EnvHistory.INTERVAL_MS;
      const date: Date = new Date(time);
      const hour: number = date.getHours() + date.getMinutes() / 60;
      const phase: number = (hour - 9) / 24 * Math.PI * 2;

      temperatures.push(baseTemperature + Math.sin(phase) * 3.2 + (EnvHistory.noise(i, seed) - 0.5) * 0.8);
      humidities.push(baseHumidity - Math.sin(phase) * 7 + (EnvHistory.noise(i, seed + 1) - 0.5) * 1.6);

      const daylight: number = hour >= 6 && hour <= 18 ? Math.sin(Math.PI * (hour - 6) / 12) : 0;
      illuminances.push(baseIlluminance * (0.07 + 0.93 * daylight) *
        (0.97 + EnvHistory.noise(i, seed + 2) * 0.05));
      smokes.push(Math.max(0, baseSmoke + Math.sin((hour - 3) / 24 * Math.PI * 2) * 2 +
        (EnvHistory.noise(i, seed + 3) - 0.5) * 2.5));
      // 电量：白天放电、夜间补电的缓慢起伏，只作为趋势示意
      batteries.push(baseBattery + Math.sin((hour - 8) / 24 * Math.PI * 2) * 3.5 +
        (EnvHistory.noise(i, seed + 4) - 0.5) * 1.2);

      times.push(time);
    }

    const scaledTemperatures: number[] = EnvHistory.smooth(EnvHistory.scaleToMean(temperatures, baseTemperature));
    const scaledHumidities: number[] = EnvHistory.smooth(EnvHistory.scaleToMean(humidities, baseHumidity));
    const scaledIlluminances: number[] = EnvHistory.smooth(EnvHistory.scaleToMean(illuminances, baseIlluminance));
    const scaledSmokes: number[] = EnvHistory.smooth(EnvHistory.scaleToMean(smokes, baseSmoke));
    const scaledBatteries: number[] = EnvHistory.smooth(EnvHistory.scaleToMean(batteries, baseBattery));

    const points: EnvPoint[] = [];
    for (let i = 0; i < times.length; i++) {
      const point: EnvPoint = new EnvPoint();
      point.time = times[i];
      point.temperature = scaledTemperatures[i];
      point.humidity = Math.min(100, Math.max(0, scaledHumidities[i]));
      point.illuminance = Math.max(0, scaledIlluminances[i]);
      point.smoke = Math.max(0, scaledSmokes[i]);
      point.battery = Math.min(100, Math.max(0, scaledBatteries[i]));
      points.push(point);
    }
    return points;
  }

  /** 机巢 ID 对应的确定性种子，确保各机巢的演示曲线不同。 */
  static seedFor(nestId: string): number {
    return Math.round(nestSeed(nestId) * 10000);
  }

  /**
   * 取某台机巢的 24 小时趋势。
   *
   * 01 有至少 3 个开发板采样桶时使用真实历史，否则以及其余本地机巢使用
   * 按自身读数与 ID 生成的演示曲线。
   *
   * @param nest 机巢
   * @param history 01 的历史采样
   * @returns 24 小时趋势点
   */
  static pointsFor(nest: Nest, history: HistoryPoint[]): EnvPoint[] {
    if (nest.id === 'n1') {
      // 01 只用开发板真实历史；没有上报时返回空，由页面显示 --
      return history.length > 0 ? EnvHistory.fromHistory(history) : [];
    }
    return EnvHistory.points(nest.temperature, nest.humidity, nest.illuminance, nest.smoke, nest.battery,
      EnvHistory.seedFor(nest.id));
  }

  /**
   * 把历史采样桶铺到完整 24 小时网格上。
   *
   * 记录开始之前的时间段沿用最早一条读数，曲线始终按 24 小时横轴展示。
   *
   * @param history 历史采样
   * @returns 24 小时趋势点
   */
  static fromHistory(history: HistoryPoint[]): EnvPoint[] {
    const points: EnvPoint[] = [];
    if (history.length === 0) {
      return points;
    }
    const end: number = Math.floor(Date.now() / EnvHistory.INTERVAL_MS) * EnvHistory.INTERVAL_MS;
    const start: number = end - EnvHistory.HOURS * 60 * 60 * 1000;
    let cursor: number = 0;
    let last: HistoryPoint = history[0];
    for (let i = 0; i <= EnvHistory.SEGMENTS; i++) {
      const time: number = start + i * EnvHistory.INTERVAL_MS;
      while (cursor < history.length && history[cursor].time <= time) {
        last = history[cursor];
        cursor += 1;
      }
      const point: EnvPoint = new EnvPoint();
      point.time = time;
      point.temperature = last.temperature;
      point.humidity = last.humidity;
      point.illuminance = last.illuminance;
      point.smoke = last.smoke;
      point.battery = last.battery;
      points.push(point);
    }
    return points;
  }

  /**
   * 确定性伪随机噪声，返回值位于 0—1。
   *
   * @param index 采样序号
   * @param salt 种子偏移
   * @returns 0—1 的扰动值
   */
  private static noise(index: number, salt: number): number {
    const value: number = Math.sin((index + 1) * 12.9898 + salt * 78.233) * 43758.5453;
    return value - Math.floor(value);
  }

  /**
   * 三点平滑，消掉逐点噪声，让趋势线更连贯。
   *
   * @param values 原始序列
   * @returns 平滑后的序列
   */
  private static smooth(values: number[]): number[] {
    if (values.length < 3) {
      return values;
    }
    const result: number[] = [];
    for (let i = 0; i < values.length; i++) {
      if (i === 0 || i === values.length - 1) {
        result.push(values[i]);
        continue;
      }
      result.push((values[i - 1] + values[i] * 2 + values[i + 1]) / 4);
    }
    return result;
  }

  /**
   * 按均值缩放序列，让曲线均值与平均读数一致。
   *
   * @param values 原始序列
   * @param targetMean 目标均值
   * @returns 缩放后的序列
   */
  private static scaleToMean(values: number[], targetMean: number): number[] {
    let sum: number = 0;
    for (const value of values) {
      sum += value;
    }
    const mean: number = values.length === 0 ? 0 : sum / values.length;
    if (mean <= 0) {
      return values;
    }
    const factor: number = targetMean / mean;
    const result: number[] = [];
    for (const value of values) {
      result.push(value * factor);
    }
    return result;
  }
}