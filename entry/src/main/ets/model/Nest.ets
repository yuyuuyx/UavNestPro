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
  lid: LidState = LidState.Closed;
  charging: ChargingState = ChargingState.Idle;
  /** 电池电量百分比（0-100），null 表示设备未上报。 */
  battery: number | null = null;
  mode: WorkMode = WorkMode.Auto;
  longitude: number = 0;
  latitude: number = 0;
  address: string = '';
  updatedAt: number = 0;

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
    copy.lid = this.lid;
    copy.charging = this.charging;
    copy.battery = this.battery;
    copy.mode = this.mode;
    copy.longitude = this.longitude;
    copy.latitude = this.latitude;
    copy.address = this.address;
    copy.updatedAt = this.updatedAt;
    return copy;
  }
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
  lid?: string;
  charging?: string;
  battery?: number | null;
  mode?: string;
  longitude?: number;
  latitude?: number;
  address?: string;
  updatedAt?: number;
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
  nest.lid = lidStateOf(dto.lid);
  nest.charging = chargingStateOf(dto.charging);
  nest.battery = dto.battery === undefined ? null : dto.battery;
  nest.mode = workModeOf(dto.mode);
  nest.longitude = dto.longitude === undefined ? 0 : dto.longitude;
  nest.latitude = dto.latitude === undefined ? 0 : dto.latitude;
  nest.address = dto.address === undefined ? '' : dto.address;
  nest.updatedAt = dto.updatedAt === undefined ? 0 : dto.updatedAt;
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
    lid: nest.lid,
    charging: nest.charging,
    battery: nest.battery,
    mode: nest.mode,
    longitude: nest.longitude,
    latitude: nest.latitude,
    address: nest.address,
    updatedAt: nest.updatedAt
  };
  return dto;
}
