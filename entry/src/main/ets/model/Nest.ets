/** 机巢运行状态。 */
export enum NestStatus {
  Online = 'online',
  Alarm = 'alarm',
  Charging = 'charging',
  Offline = 'offline'
}

/** 机巢工作模式。 */
export enum WorkMode {
  Auto = 'AUTO',
  Manual = 'MANUAL'
}

/** 舱盖状态。 */
export enum LidState {
  Open = 'open',
  Closed = 'closed'
}

/** 充电状态。 */
export enum ChargingState {
  Idle = 'idle',
  Charging = 'charging'
}

/**
 * 环境读数。
 *
 * 未上报时以 null 表示，展示层统一渲染为 "--"，避免把字符串当作数据。
 */
export class Nest {
  id: string = '';
  name: string = '';
  deviceId: string = '';
  status: NestStatus = NestStatus.Offline;
  temperature: number | null = null;
  humidity: number | null = null;
  illuminance: number | null = null;
  /** 烟雾浓度，量纲与固件一致（0—1）。 */
  smoke: number | null = null;
  /** 水浸：true 报警。 */
  waterLeak: boolean | null = null;
  /** 门磁：true 打开。 */
  doorMagnet: boolean | null = null;
  /** 人体红外：true 有人。 */
  pir: boolean | null = null;
  /** 六轴倾角（度）。 */
  tiltX: number | null = null;
  tiltY: number | null = null;
  tiltZ: number | null = null;
  lid: LidState = LidState.Closed;
  charging: ChargingState = ChargingState.Idle;
  /** 电池电量百分比（0-100），null 表示设备未上报。 */
  battery: number | null = null;
  mode: WorkMode = WorkMode.Auto;
  longitude: number = 0;
  latitude: number = 0;
  address: string = '';
  updatedAt: number = 0;

  /* ---------------- 阈值配置（设备管理页维护，默认值见需求文档） ---------------- */

  /** 温度上限（℃），默认 40。 */
  tempHigh: number = 40;
  /** 温度回差（℃），默认 3。 */
  tempHysteresis: number = 3;
  /** 烟雾阈值，量纲与固件一致（固件 gas 为 0—100，默认告警线 50）。 */
  smokeLimit: number = 50;
  /** 水浸告警使能。 */
  waterEnabled: boolean = true;
  /** 倾角阈值（度），默认 15。 */
  tiltLimit: number = 15;
  /** 上报周期（秒）。 */
  reportPeriod: number = 3;

  /**
   * 复制机巢。
   *
   * @returns 新机巢对象
   */
  clone(): Nest {
    const copy: Nest = new Nest();
    copy.id = this.id;
    copy.name = this.name;
    copy.deviceId = this.deviceId;
    copy.status = this.status;
    copy.temperature = this.temperature;
    copy.humidity = this.humidity;
    copy.illuminance = this.illuminance;
    copy.smoke = this.smoke;
    copy.waterLeak = this.waterLeak;
    copy.doorMagnet = this.doorMagnet;
    copy.pir = this.pir;
    copy.tiltX = this.tiltX;
    copy.tiltY = this.tiltY;
    copy.tiltZ = this.tiltZ;
    copy.lid = this.lid;
    copy.charging = this.charging;
    copy.battery = this.battery;
    copy.mode = this.mode;
    copy.longitude = this.longitude;
    copy.latitude = this.latitude;
    copy.address = this.address;
    copy.updatedAt = this.updatedAt;
    copy.tempHigh = this.tempHigh;
    copy.tempHysteresis = this.tempHysteresis;
    copy.smokeLimit = this.smokeLimit;
    copy.waterEnabled = this.waterEnabled;
    copy.tiltLimit = this.tiltLimit;
    copy.reportPeriod = this.reportPeriod;
    return copy;
  }
}

/**
 * 本地演示机巢的手动编辑数据。
 *
 * 只用于「修改机巢数据」页：把一次保存的全部字段一起提交给仓库，
 * 避免用一长串参数描述每个开关量。
 */
export class LocalNestEdit {
  nestId: string = '';
  temperature: number = 0;
  humidity: number = 0;
  illuminance: number = 0;
  smoke: number = 0;
  battery: number = 0;
  /** 倾角（度），写入 tiltX；null 表示保持原值。 */
  tilt: number | null = null;
  /** 水浸：true 报警。 */
  waterLeak: boolean = false;
  /** 门磁：true 打开。 */
  doorMagnet: boolean = false;
  /** 人体红外：true 有人。 */
  pir: boolean = false;
  /** 充电状态。 */
  charging: ChargingState = ChargingState.Idle;
  /** 运行模式。 */
  mode: WorkMode = WorkMode.Auto;
  /** 舱盖状态。 */
  lid: LidState = LidState.Closed;
  /** 设备是否在线；离线时只保存快照，不参与新增告警判定。 */
  online: boolean = true;
}

/** 机巢持久化结构。 */
export interface NestDto {
  id?: string;
  name?: string;
  deviceId?: string;
  status?: string;
  temperature?: number | null;
  humidity?: number | null;
  illuminance?: number | null;
  smoke?: number | null;
  waterLeak?: boolean | null;
  doorMagnet?: boolean | null;
  pir?: boolean | null;
  tiltX?: number | null;
  tiltY?: number | null;
  tiltZ?: number | null;
  lid?: string;
  charging?: string;
  battery?: number | null;
  mode?: string;
  longitude?: number;
  latitude?: number;
  address?: string;
  updatedAt?: number;
  tempHigh?: number;
  tempHysteresis?: number;
  smokeLimit?: number;
  waterEnabled?: boolean;
  tiltLimit?: number;
  reportPeriod?: number;
}

/**
 * 字符串还原为运行状态。
 *
 * @param raw 原始字符串
 * @returns 运行状态
 */
export function nestStatusOf(raw: string | undefined): NestStatus {
  if (raw === NestStatus.Online) {
    return NestStatus.Online;
  }
  if (raw === NestStatus.Alarm) {
    return NestStatus.Alarm;
  }
  if (raw === NestStatus.Charging) {
    return NestStatus.Charging;
  }
  return NestStatus.Offline;
}

/**
 * 字符串还原为工作模式。
 *
 * @param raw 原始字符串
 * @returns 工作模式
 */
export function workModeOf(raw: string | undefined): WorkMode {
  return raw === WorkMode.Manual ? WorkMode.Manual : WorkMode.Auto;
}

/**
 * 字符串还原为舱盖状态。
 *
 * @param raw 原始字符串
 * @returns 舱盖状态
 */
export function lidStateOf(raw: string | undefined): LidState {
  return raw === LidState.Open ? LidState.Open : LidState.Closed;
}

/**
 * 字符串还原为充电状态。
 *
 * @param raw 原始字符串
 * @returns 充电状态
 */
export function chargingStateOf(raw: string | undefined): ChargingState {
  return raw === ChargingState.Charging ? ChargingState.Charging : ChargingState.Idle;
}

/**
 * DTO 转机巢。
 *
 * @param dto 持久化结构
 * @returns 机巢对象
 */
export function nestFromDto(dto: NestDto): Nest {
  const nest: Nest = new Nest();
  nest.id = dto.id === undefined ? '' : dto.id;
  nest.name = dto.name === undefined ? '' : dto.name;
  nest.deviceId = dto.deviceId === undefined ? '' : dto.deviceId;
  nest.status = nestStatusOf(dto.status);
  nest.temperature = dto.temperature === undefined ? null : dto.temperature;
  nest.humidity = dto.humidity === undefined ? null : dto.humidity;
  nest.illuminance = dto.illuminance === undefined ? null : dto.illuminance;
  nest.smoke = dto.smoke === undefined ? null : dto.smoke;
  nest.waterLeak = dto.waterLeak === undefined ? null : dto.waterLeak;
  nest.doorMagnet = dto.doorMagnet === undefined ? null : dto.doorMagnet;
  nest.pir = dto.pir === undefined ? null : dto.pir;
  nest.tiltX = dto.tiltX === undefined ? null : dto.tiltX;
  nest.tiltY = dto.tiltY === undefined ? null : dto.tiltY;
  nest.tiltZ = dto.tiltZ === undefined ? null : dto.tiltZ;
  nest.lid = lidStateOf(dto.lid);
  nest.charging = chargingStateOf(dto.charging);
  nest.battery = dto.battery === undefined ? null : dto.battery;
  nest.mode = workModeOf(dto.mode);
  nest.longitude = dto.longitude === undefined ? 0 : dto.longitude;
  nest.latitude = dto.latitude === undefined ? 0 : dto.latitude;
  nest.address = dto.address === undefined ? '' : dto.address;
  nest.updatedAt = dto.updatedAt === undefined ? 0 : dto.updatedAt;
  nest.tempHigh = dto.tempHigh === undefined ? 40 : dto.tempHigh;
  nest.tempHysteresis = dto.tempHysteresis === undefined ? 3 : dto.tempHysteresis;
  nest.smokeLimit = dto.smokeLimit === undefined ? 50 : dto.smokeLimit;
  nest.waterEnabled = dto.waterEnabled === undefined ? true : dto.waterEnabled;
  nest.tiltLimit = dto.tiltLimit === undefined ? 15 : dto.tiltLimit;
  nest.reportPeriod = dto.reportPeriod === undefined ? 3 : dto.reportPeriod;
  return nest;
}

/**
 * 机巢转 DTO。
 *
 * @param nest 机巢
 * @returns 持久化结构
 */
export function nestToDto(nest: Nest): NestDto {
  const dto: NestDto = {
    id: nest.id,
    name: nest.name,
    deviceId: nest.deviceId,
    status: nest.status,
    temperature: nest.temperature,
    humidity: nest.humidity,
    illuminance: nest.illuminance,
    smoke: nest.smoke,
    waterLeak: nest.waterLeak,
    doorMagnet: nest.doorMagnet,
    pir: nest.pir,
    tiltX: nest.tiltX,
    tiltY: nest.tiltY,
    tiltZ: nest.tiltZ,
    lid: nest.lid,
    charging: nest.charging,
    battery: nest.battery,
    mode: nest.mode,
    longitude: nest.longitude,
    latitude: nest.latitude,
    address: nest.address,
    updatedAt: nest.updatedAt,
    tempHigh: nest.tempHigh,
    tempHysteresis: nest.tempHysteresis,
    smokeLimit: nest.smokeLimit,
    waterEnabled: nest.waterEnabled,
    tiltLimit: nest.tiltLimit,
    reportPeriod: nest.reportPeriod
  };
  return dto;
}
