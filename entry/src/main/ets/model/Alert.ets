/** 告警类型。 */
export enum AlertType {
  Temperature = 'temperature',
  Smoke = 'smoke',
  Water = 'water',
  Tilt = 'tilt',
  Intrusion = 'intrusion',
  LidTimeout = 'lidTimeout',
  Battery = 'battery'
}

/** 告警等级。 */
export enum AlertLevel {
  Critical = 'critical',
  Warning = 'warning',
  Info = 'info'
}

/** 告警处理状态。 */
export enum AlertState {
  Pending = 'pending',
  Done = 'done'
}

/** 机巢告警记录。 */
export class AlertRecord {
  id: string = '';
  nestId: string = '';
  type: AlertType = AlertType.Temperature;
  level: AlertLevel = AlertLevel.Info;
  /** 触发值；开关量告警固定为 1。 */
  value: number = 0;
  /** 阈值；开关量告警固定为 1。 */
  threshold: number = 0;
  /** 展示单位，如 ℃ / ppm / °。 */
  unit: string = '';
  /** 是否为开关量告警（水浸、入侵等）。 */
  binary: boolean = false;
  time: number = 0;
  state: AlertState = AlertState.Pending;
  read: boolean = false;
  /** 处理人；未处理时为空。 */
  handledBy: string = '';

  /**
   * 复制告警。
   *
   * @returns 新告警对象
   */
  clone(): AlertRecord {
    const copy: AlertRecord = new AlertRecord();
    copy.id = this.id;
    copy.nestId = this.nestId;
    copy.type = this.type;
    copy.level = this.level;
    copy.value = this.value;
    copy.threshold = this.threshold;
    copy.unit = this.unit;
    copy.binary = this.binary;
    copy.time = this.time;
    copy.state = this.state;
    copy.read = this.read;
    copy.handledBy = this.handledBy;
    return copy;
  }
}

/** 告警持久化结构。 */
export interface AlertDto {
  id?: string;
  nestId?: string;
  type?: string;
  level?: string;
  value?: number;
  threshold?: number;
  unit?: string;
  binary?: boolean;
  time?: number;
  state?: string;
  read?: boolean;
  handledBy?: string;
}

/**
 * 字符串还原为告警类型。
 *
 * @param raw 原始字符串
 * @returns 告警类型
 */
export function alertTypeOf(raw: string | undefined): AlertType {
  if (raw === AlertType.Smoke) {
    return AlertType.Smoke;
  }
  if (raw === AlertType.Water) {
    return AlertType.Water;
  }
  if (raw === AlertType.Tilt) {
    return AlertType.Tilt;
  }
  if (raw === AlertType.Intrusion) {
    return AlertType.Intrusion;
  }
  if (raw === AlertType.LidTimeout) {
    return AlertType.LidTimeout;
  }
  if (raw === AlertType.Battery) {
    return AlertType.Battery;
  }
  return AlertType.Temperature;
}

/**
 * 字符串还原为告警等级。
 *
 * @param raw 原始字符串
 * @returns 告警等级
 */
export function alertLevelOf(raw: string | undefined): AlertLevel {
  if (raw === AlertLevel.Critical) {
    return AlertLevel.Critical;
  }
  if (raw === AlertLevel.Warning) {
    return AlertLevel.Warning;
  }
  return AlertLevel.Info;
}

/**
 * 字符串还原为告警状态。
 *
 * @param raw 原始字符串
 * @returns 告警状态
 */
export function alertStateOf(raw: string | undefined): AlertState {
  return raw === AlertState.Done ? AlertState.Done : AlertState.Pending;
}

/**
 * DTO 转告警。
 *
 * @param dto 持久化结构
 * @returns 告警对象
 */
export function alertFromDto(dto: AlertDto): AlertRecord {
  const alert: AlertRecord = new AlertRecord();
  alert.id = dto.id === undefined ? '' : dto.id;
  alert.nestId = dto.nestId === undefined ? '' : dto.nestId;
  alert.type = alertTypeOf(dto.type);
  alert.level = alertLevelOf(dto.level);
  alert.value = dto.value === undefined ? 0 : dto.value;
  alert.threshold = dto.threshold === undefined ? 0 : dto.threshold;
  alert.unit = dto.unit === undefined ? '' : dto.unit;
  alert.binary = dto.binary === true;
  alert.time = dto.time === undefined ? 0 : dto.time;
  alert.state = alertStateOf(dto.state);
  alert.read = dto.read === true;
  alert.handledBy = dto.handledBy === undefined ? '' : dto.handledBy;
  return alert;
}

/**
 * 告警转 DTO。
 *
 * @param alert 告警
 * @returns 持久化结构
 */
export function alertToDto(alert: AlertRecord): AlertDto {
  const dto: AlertDto = {
    id: alert.id,
    nestId: alert.nestId,
    type: alert.type,
    level: alert.level,
    value: alert.value,
    threshold: alert.threshold,
    unit: alert.unit,
    binary: alert.binary,
    time: alert.time,
    state: alert.state,
    read: alert.read,
    handledBy: alert.handledBy
  };
  return dto;
}
