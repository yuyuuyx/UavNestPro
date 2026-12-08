import { AlertLevel, AlertRecord, AlertState, AlertType } from '../model/Alert';
import { ChargingState, LidState, Nest, NestStatus, WorkMode } from '../model/Nest';
import { Account, UserRole } from '../model/User';

/**
 * 内置演示账号。
 *
 * 正式项目应删除种子数据，改为服务端登录。
 *
 * @returns 账号列表
 */
export function createBuiltinAccounts(): Account[] {
  const admin: Account = new Account();
  admin.id = 'admin';
  admin.username = 'admin';
  admin.password = '123456';
  admin.displayName = '';
  admin.role = UserRole.Admin;
  admin.createdAt = 0;

  const user: Account = new Account();
  user.id = 'user';
  user.username = 'user';
  user.password = '123456';
  user.displayName = '';
  user.role = UserRole.User;
  user.createdAt = 0;

  return [admin, user];
}

function createNest(id: string, name: string, deviceId: string, status: NestStatus, temperature: number,
  humidity: number, illuminance: number, lid: LidState, charging: ChargingState, battery: number, mode: WorkMode,
  longitude: number, latitude: number, address: string, updatedAgo: number): Nest {
  const nest: Nest = new Nest();
  nest.id = id;
  nest.name = name;
  nest.deviceId = deviceId;
  nest.status = status;
  nest.temperature = temperature;
  nest.humidity = humidity;
  nest.illuminance = illuminance;
  nest.lid = lid;
  nest.charging = charging;
  nest.battery = battery;
  nest.mode = mode;
  nest.longitude = longitude;
  nest.latitude = latitude;
  nest.address = address;
  nest.updatedAt = Date.now() - updatedAgo;
  return nest;
}

/**
 * 内置演示机巢的演示电量。
 *
 * 既用于首次启动的演示数据，也用于旧版本数据（没有电量字段）的升级补齐。
 */
export const DEMO_NEST_BATTERY: Map<string, number> = new Map<string, number>([
  ['n1', 82],
  ['n2', 46],
  ['n3', 63],
  ['n4', 18],
  ['n5', 91],
  ['n6', 74]
]);

/**
 * 内置机巢数据。
 *
 * @returns 机巢列表
 */
export function createDefaultNests(): Nest[] {
  const nests: Nest[] = [];
  nests.push(createNest('n1', '西安航空学院机巢-01', 'DN-2026-01', NestStatus.Online, 26.4, 52, 680,
    LidState.Closed, ChargingState.Idle, DEMO_NEST_BATTERY.get('n1') ?? 0, WorkMode.Auto, 108.9465, 34.3268,
    '西安市阎良区航空城大道', 40000));
  nests.push(createNest('n2', '无人机机巢-02', 'DN-2026-02', NestStatus.Alarm, 41.2, 38, 910,
    LidState.Closed, ChargingState.Idle, DEMO_NEST_BATTERY.get('n2') ?? 0, WorkMode.Auto, 109.0128, 34.3552,
    '西安市阎良区迎宾路', 120000));
  nests.push(createNest('n3', '无人机机巢-03', 'DN-2026-03', NestStatus.Charging, 24.8, 56, 120,
    LidState.Closed, ChargingState.Charging, DEMO_NEST_BATTERY.get('n3') ?? 0, WorkMode.Manual, 108.9210, 34.3890,
    '西安市临潼区秦汉大道', 75000));
  nests.push(createNest('n4', '无人机机巢-04', 'DN-2026-04', NestStatus.Offline, 19.6, 61, 0,
    LidState.Closed, ChargingState.Idle, DEMO_NEST_BATTERY.get('n4') ?? 0, WorkMode.Auto, 108.8732, 34.3115,
    '西安市高陵区鹿苑大道', 3600000));
  nests.push(createNest('n5', '无人机机巢-05', 'DN-2026-05', NestStatus.Online, 29.1, 44, 1250,
    LidState.Open, ChargingState.Idle, DEMO_NEST_BATTERY.get('n5') ?? 0, WorkMode.Auto, 108.9888, 34.3012,
    '西安市阎良区蓝天路', 25000));
  nests.push(createNest('n6', '无人机机巢-06', 'DN-2026-06', NestStatus.Online, 27.6, 49, 430,
    LidState.Closed, ChargingState.Idle, DEMO_NEST_BATTERY.get('n6') ?? 0, WorkMode.Manual, 108.9355, 34.3728,
    '西安市阎良区航空一路', 60000));
  return nests;
}

function createAlert(id: string, nestId: string, type: AlertType, level: AlertLevel, value: number,
  threshold: number, unit: string, binary: boolean, timeAgo: number, state: AlertState,
  read: boolean): AlertRecord {
  const alert: AlertRecord = new AlertRecord();
  alert.id = id;
  alert.nestId = nestId;
  alert.type = type;
  alert.level = level;
  alert.value = value;
  alert.threshold = threshold;
  alert.unit = unit;
  alert.binary = binary;
  alert.time = Date.now() - timeAgo;
  alert.state = state;
  alert.read = read;
  return alert;
}

/**
 * 内置告警数据。
 *
 * @returns 告警列表
 */
export function createDefaultAlerts(): AlertRecord[] {
  const alerts: AlertRecord[] = [];
  alerts.push(createAlert('a1', 'n2', AlertType.Temperature, AlertLevel.Critical, 41.2, 40, '℃', false,
    180000, AlertState.Pending, false));
  alerts.push(createAlert('a2', 'n2', AlertType.Smoke, AlertLevel.Critical, 320, 200, 'ppm', false,
    620000, AlertState.Pending, false));
  alerts.push(createAlert('a3', 'n1', AlertType.Water, AlertLevel.Warning, 1, 1, '', true,
    1800000, AlertState.Pending, false));
  alerts.push(createAlert('a4', 'n4', AlertType.Tilt, AlertLevel.Warning, 12.4, 8, '°', false,
    5400000, AlertState.Done, true));
  alerts.push(createAlert('a5', 'n5', AlertType.Intrusion, AlertLevel.Info, 1, 1, '', true,
    9000000, AlertState.Done, true));
  alerts.push(createAlert('a6', 'n3', AlertType.LidTimeout, AlertLevel.Info, 1, 1, '', true,
    12600000, AlertState.Done, true));
  return alerts;
}
