import { common } from '@kit.AbilityKit';
import { AppConstants } from '../common/AppConstants';
import { Logger } from '../common/Logger';
import {
  Account,
  AccountDto,
  accountFromDto,
  accountToDto,
  Permission,
  permissionsOf,
  Session,
  SessionDto,
  sessionFromDto,
  sessionToDto,
  UserRole
} from '../model/User';
import { AuthError, AuthResult } from '../model/Auth';
import {
  AlertDto,
  AlertLevel,
  AlertRecord,
  AlertState,
  AlertType,
  alertFromDto,
  alertToDto
} from '../model/Alert';
import { AuditLog, AuditLogDto, auditLogFromDto, auditLogToDto, LogKind } from '../model/AuditLog';
import { NestCommand } from '../model/Command';
import {
  ChargingState,
  LidState,
  Nest,
  NestDto,
  nestFromDto,
  NestStatus,
  nestToDto,
  WorkMode
} from '../model/Nest';
import { PreferencesStore } from './PreferencesStore';
import { DeviceEvent, LinkConfig, TelemetrySnapshot } from '../link/DeviceLink';
import { createBuiltinAccounts, createDefaultAlerts, createDefaultNests, DEMO_NEST_BATTERY } from './SeedData';
import { ThemeMode, themeModeOf } from '../theme/AppTheme';

/** 自检结果。 */
export class SelfCheckResult {
  deviceCount: number = 0;
  alarmCount: number = 0;
}

/**
 * 应用数据仓库。
 *
 * 负责账号、会话、机巢、告警、审计日志与偏好设置的持久化和业务规则，
 * 页面只读取快照并通过本类执行操作。
 */
export class AppRepository {
  private static instance: AppRepository | null = null;

  private readonly store: PreferencesStore = new PreferencesStore();
  private accounts: Account[] = [];
  private logs: AuditLog[] = [];
  private nests: Nest[] = [];
  private alerts: AlertRecord[] = [];
  private session: Session | null = null;
  private sessionPersisted: boolean = false;
  private themeMode: ThemeMode = ThemeMode.Light;
  private themeManuallySet: boolean = false;
  private notificationsEnabled: boolean = true;
  private failedAttempts: number = 0;
  private lockUntil: number = 0;
  private linkConfig: LinkConfig = new LinkConfig();
  /** 遥测高频刷新，持久化按秒节流，避免每 3 秒写一次存储。 */
  private lastTelemetryPersist: number = 0;

  /**
   * 获取单例。
   *
   * @returns 仓库实例
   */
  static getInstance(): AppRepository {
    if (AppRepository.instance === null) {
      AppRepository.instance = new AppRepository();
    }
    return AppRepository.instance;
  }

  /**
   * 初始化：读取全部持久化数据，首次启动写入演示数据。
   *
   * @param context 应用上下文
   */
  async initialize(context: common.UIAbilityContext): Promise<void> {
    await this.store.open(context);
    const storedTheme: string = this.store.getString(AppConstants.KEY_THEME, '');
    this.themeMode = themeModeOf(storedTheme.length === 0 ? ThemeMode.Light : storedTheme);
    this.themeManuallySet = this.store.getBoolean(AppConstants.KEY_THEME_MANUAL, false);
    this.notificationsEnabled = this.store.getBoolean(AppConstants.KEY_NOTIFICATIONS, true);
    this.failedAttempts = this.store.getNumber(AppConstants.KEY_FAILED_ATTEMPTS, 0);
    this.lockUntil = this.store.getNumber(AppConstants.KEY_LOCK_UNTIL, 0);

    this.loadAccounts();
    this.loadNests();
    this.repairNestCoordinates();
    this.loadAlerts();
    this.linkConfig = this.readLinkConfig();
    this.logs = this.readLogs();
    this.session = this.restoreSession();
    if (this.logs.length === 0) {
      this.appendLog(LogKind.SystemStarted, '', '', '', 'system');
    }
    Logger.info('Repository initialized.');
  }

  /* ---------------- 偏好设置 ---------------- */

  getThemeMode(): ThemeMode {
    return this.themeMode;
  }

  /**
   * 保存主题。
   *
   * @param mode 主题模式
   * @param manual 是否为用户手动选择；手动选择后不再跟随系统
   */
  setThemeMode(mode: ThemeMode, manual: boolean = true): void {
    this.themeMode = mode;
    this.store.putString(AppConstants.KEY_THEME, mode);
    if (manual) {
      this.themeManuallySet = true;
      this.store.putBoolean(AppConstants.KEY_THEME_MANUAL, true);
    }
  }

  /**
   * 是否已由用户手动选择主题。
   *
   * @returns 手动选择时为 true
   */
  isThemeManuallySet(): boolean {
    return this.themeManuallySet;
  }

  /**
   * 设置是否跟随系统主题。
   *
   * @param enabled 是否跟随系统
   */
  setFollowSystemTheme(enabled: boolean): void {
    this.themeManuallySet = !enabled;
    this.store.putBoolean(AppConstants.KEY_THEME_MANUAL, this.themeManuallySet);
  }

  isNotificationEnabled(): boolean {
    return this.notificationsEnabled;
  }

  /**
   * 保存通知开关。
   *
   * @param enabled 是否开启
   */
  setNotificationEnabled(enabled: boolean): void {
    this.notificationsEnabled = enabled;
    this.store.putBoolean(AppConstants.KEY_NOTIFICATIONS, enabled);
  }

  /* ---------------- 账号与会话 ---------------- */

  /**
   * 账号快照。
   *
   * @returns 账号列表
   */
  listAccounts(): Account[] {
    const result: Account[] = [];
    for (const account of this.accounts) {
      result.push(account.clone());
    }
    return result;
  }

  /**
   * 按 ID 查找账号。
   *
   * @param accountId 账号 ID
   * @returns 账号副本
   */
  findAccount(accountId: string): Account | null {
    const account: Account | null = this.findAccountInternal(accountId);
    return account === null ? null : account.clone();
  }

  /**
   * 当前会话。
   *
   * @returns 会话副本或 null
   */
  currentSession(): Session | null {
    if (this.session === null) {
      return null;
    }
    if (this.session.expiresAt <= Date.now()) {
      this.signOut();
      return null;
    }
    return this.session.clone();
  }

  isSignedIn(): boolean {
    if (this.session === null) {
      return false;
    }
    if (this.session.expiresAt <= Date.now()) {
      this.signOut();
      return false;
    }
    return true;
  }

  /**
   * 判断当前会话是否具备权限。
   *
   * @param permission 权限
   * @returns 是否具备
   */
  hasPermission(permission: Permission): boolean {
    if (!this.isSignedIn()) {
      return false;
    }
    return permissionsOf(this.session === null ? UserRole.User : this.session.role).includes(permission);
  }

  /**
   * 登录。
   *
   * @param username 用户名
   * @param password 密码
   * @param remember 是否持久保存会话
   * @returns 登录结果
   */
  authenticate(username: string, password: string, remember: boolean): AuthResult {
    const remainingLock: number = this.lockSecondsRemaining();
    if (remainingLock > 0) {
      return AuthResult.failure(AuthError.Locked, 0, remainingLock);
    }
    const account: Account | null = this.findAccountByUsername(username);
    if (account === null || account.password !== password) {
      this.failedAttempts += 1;
      if (this.failedAttempts >= AppConstants.MAX_LOGIN_ATTEMPTS) {
        this.failedAttempts = 0;
        this.lockUntil = Date.now() + AppConstants.LOCKOUT_DURATION_MS;
        this.persistLimiter();
        this.appendLog(LogKind.LoginFailed, username, 'locked', '', username);
        return AuthResult.failure(AuthError.Locked, 0,
          Math.ceil(AppConstants.LOCKOUT_DURATION_MS / 1000));
      }
      this.persistLimiter();
      this.appendLog(LogKind.LoginFailed, username, account === null ? 'notFound' : 'wrongPassword', '', username);
      return AuthResult.failure(account === null ? AuthError.UserNotFound : AuthError.WrongPassword,
        this.remainingAttempts());
    }

    this.failedAttempts = 0;
    this.lockUntil = 0;
    this.persistLimiter();
    this.session = this.createSession(account);
    this.sessionPersisted = remember;
    if (remember) {
      this.persistSession();
    } else {
      this.store.remove(AppConstants.KEY_SESSION);
    }
    this.appendLog(LogKind.LoginSucceeded, account.username, account.role);
    return AuthResult.success();
  }

  /**
   * 注册普通用户。
   *
   * @param username 用户名
   * @param password 密码
   * @returns 注册结果
   */
  register(username: string, password: string): AuthResult {
    if (this.findAccountByUsername(username) !== null) {
      return AuthResult.failure(AuthError.UsernameTaken);
    }
    const account: Account = new Account();
    account.id = this.createId('u');
    account.username = username.trim();
    account.password = password;
    account.displayName = username.trim();
    account.role = UserRole.User;
    account.createdAt = Date.now();
    this.accounts.push(account);
    this.persistAccounts();
    this.appendLog(LogKind.Registered, account.username, '', '', account.username);
    return AuthResult.success();
  }

  /**
   * 管理员修改账号。
   *
   * @param accountId 账号 ID
   * @param username 新用户名
   * @param password 新密码
   * @returns 修改结果
   */
  updateAccount(accountId: string, username: string, password: string): AuthResult {
    const account: Account | null = this.findAccountInternal(accountId);
    if (account === null) {
      return AuthResult.failure(AuthError.UserNotFound);
    }
    const duplicated: Account | null = this.findAccountByUsername(username);
    if (duplicated !== null && duplicated.id !== accountId) {
      return AuthResult.failure(AuthError.UsernameTaken);
    }
    const oldUsername: string = account.username;
    const nameChanged: boolean = oldUsername !== username;
    const passwordChanged: boolean = account.password !== password;
    account.username = username.trim();
    account.password = password;
    if (account.displayName === oldUsername || account.displayName.length === 0) {
      account.displayName = account.username;
    }
    this.persistAccounts();
    let changes: string = 'none';
    if (nameChanged && passwordChanged) {
      changes = 'username,password';
    } else if (nameChanged) {
      changes = 'username';
    } else if (passwordChanged) {
      changes = 'password';
    }
    this.appendLog(LogKind.AccountUpdated, account.username, changes);
    this.syncSession(account, nameChanged || passwordChanged);
    return AuthResult.success();
  }

  /** 退出登录。 */
  signOut(): void {
    if (this.session !== null) {
      this.appendLog(LogKind.SignedOut, this.session.username);
    }
    this.session = null;
    this.sessionPersisted = false;
    this.store.remove(AppConstants.KEY_SESSION);
  }

  /**
   * 登录锁定剩余秒数。
   *
   * @returns 秒数，0 表示未锁定
   */
  lockSecondsRemaining(): number {
    if (this.lockUntil > Date.now()) {
      return Math.ceil((this.lockUntil - Date.now()) / 1000);
    }
    if (this.lockUntil !== 0) {
      this.lockUntil = 0;
      this.failedAttempts = 0;
      this.persistLimiter();
    }
    return 0;
  }

  /**
   * 剩余可尝试次数。
   *
   * @returns 次数
   */
  remainingAttempts(): number {
    const left: number = AppConstants.MAX_LOGIN_ATTEMPTS - this.failedAttempts;
    return left > 0 ? left : 0;
  }

  /* ---------------- 机巢 ---------------- */

  /**
   * 机巢快照。
   *
   * @returns 机巢列表
   */
  listNests(): Nest[] {
    const result: Nest[] = [];
    for (const nest of this.nests) {
      result.push(nest.clone());
    }
    return result;
  }

  /**
   * 按 ID 查找机巢。
   *
   * @param nestId 机巢 ID
   * @returns 机巢副本
   */
  findNest(nestId: string): Nest | null {
    const nest: Nest | null = this.findNestInternal(nestId);
    return nest === null ? null : nest.clone();
  }

  /**
   * 新增机巢。
   *
   * @param name 名称
   * @param deviceId 设备 ID
   * @param longitude 经度
   * @param latitude 纬度
   * @returns 新机巢
   */
  addNest(name: string, deviceId: string, longitude: number, latitude: number): Nest {
    const nest: Nest = new Nest();
    nest.id = this.createId('n');
    nest.name = name;
    nest.deviceId = deviceId;
    nest.status = NestStatus.Offline;
    nest.temperature = null;
    nest.humidity = null;
    nest.illuminance = null;
    nest.lid = LidState.Closed;
    nest.charging = ChargingState.Idle;
    nest.battery = null;
    nest.mode = WorkMode.Auto;
    nest.longitude = longitude;
    nest.latitude = latitude;
    nest.address = 'GPS ' + longitude.toFixed(4) + ', ' + latitude.toFixed(4);
    nest.updatedAt = Date.now();
    this.nests.unshift(nest);
    this.persistNests();
    this.appendLog(LogKind.NestAdded, name, deviceId);
    return nest.clone();
  }

  /**
   * 确保接入配置对应的机巢存在；没有就按设备 ID 自动建档。
   *
   * 开发板连上后不需要手工「添加机巢」：只要填了设备 ID，这里补一条记录，
   * 后续属性上报就会按设备 ID 落到这台机巢上。
   *
   * @param deviceId 设备 ID
   * @returns 对应机巢；设备 ID 为空时返回 null
   */
  ensureLinkedNest(deviceId: string): Nest | null {
    const nest: Nest | null = this.ensureNestEntity(deviceId);
    return nest === null ? null : nest.clone();
  }

  /**
   * 取设备对应的机巢实体，不存在就自动建档。
   *
   * @param deviceId 设备 ID
   * @returns 内部机巢对象；设备 ID 为空时返回 null
   */
  private ensureNestEntity(deviceId: string): Nest | null {
    const id: string = deviceId.trim();
    if (id.length === 0) {
      return null;
    }
    for (const nest of this.nests) {
      if (nest.deviceId.trim().toLowerCase() === id.toLowerCase()) {
        return nest;
      }
    }
    const nest: Nest = new Nest();
    nest.id = this.createId('n');
    nest.name = this.uniqueNestName('开发板机巢');
    nest.deviceId = id;
    nest.status = NestStatus.Offline;
    nest.temperature = null;
    nest.humidity = null;
    nest.illuminance = null;
    nest.lid = LidState.Closed;
    nest.charging = ChargingState.Idle;
    nest.battery = null;
    nest.mode = WorkMode.Auto;
    // 开发板没有定位模块，坐标沿用已有设备或西安校区默认点，避免出现 0,0
    const fallback: Nest | null = this.firstLocatedNest();
    nest.longitude = fallback === null ? 108.9465 : fallback.longitude;
    nest.latitude = fallback === null ? 34.3268 : fallback.latitude;
    nest.address = '西安市阎良区 · 设备 ' + id;
    nest.updatedAt = Date.now();
    this.nests.unshift(nest);
    this.persistNests();
    this.appendLog(LogKind.NestAdded, nest.name, id);
    return nest;
  }

  /**
   * 修复历史数据里坐标为 0,0 的机巢（开发板没有定位模块时自动建档留下的）。
   */
  private repairNestCoordinates(): void {
    const fallback: Nest | null = this.firstLocatedNest();
    const longitude: number = fallback === null ? 108.9465 : fallback.longitude;
    const latitude: number = fallback === null ? 34.3268 : fallback.latitude;
    let changed: boolean = false;
    for (const nest of this.nests) {
      if (nest.longitude === 0 && nest.latitude === 0) {
        nest.longitude = longitude;
        nest.latitude = latitude;
        if (nest.address.startsWith('设备 ')) {
          nest.address = '西安市阎良区 · ' + nest.address;
        }
        changed = true;
      }
    }
    if (changed) {
      this.persistNests();
    }
  }

  /**
   * 找一个已有坐标的机巢，供新建设备继承。
   *
   * @returns 机巢；没有有效坐标时返回 null
   */
  private firstLocatedNest(): Nest | null {
    for (const nest of this.nests) {
      if (nest.longitude !== 0 || nest.latitude !== 0) {
        return nest;
      }
    }
    return null;
  }

  /**
   * 生成不重名的机巢名。
   *
   * @param base 基础名
   * @returns 可用名称
   */
  private uniqueNestName(base: string): string {
    let name: string = base;
    let index: number = 2;
    while (true) {
      let taken: boolean = false;
      for (const nest of this.nests) {
        if (nest.name === name) {
          taken = true;
          break;
        }
      }
      if (!taken) {
        return name;
      }
      name = base + ' ' + index.toString();
      index += 1;
    }
  }

  /**
   * 批量删除机巢。
   *
   * @param nestIds ID 列表
   * @returns 删除数量
   */
  deleteNests(nestIds: string[]): number {
    let removed: number = 0;
    const remain: Nest[] = [];
    for (const nest of this.nests) {
      if (nestIds.includes(nest.id)) {
        removed += 1;
      } else {
        remain.push(nest);
      }
    }
    if (removed > 0) {
      this.nests = remain;
      this.persistNests();
      this.alerts = this.alerts.filter((alert: AlertRecord) => !nestIds.includes(alert.nestId));
      this.persistAlerts();
      this.appendLog(LogKind.NestDeleted, removed.toString());
    }
    return removed;
  }

  /**
   * 执行远程指令。
   *
   * @param nestId 机巢 ID
   * @param command 指令
   * @returns 是否执行成功
   */
  executeCommand(nestId: string, command: NestCommand): boolean {
    const nest: Nest | null = this.findNestInternal(nestId);
    if (nest === null) {
      return false;
    }
    if (command === NestCommand.OpenLid) {
      nest.lid = LidState.Open;
    } else if (command === NestCommand.CloseLid) {
      nest.lid = LidState.Closed;
    } else if (command === NestCommand.StartCharging) {
      nest.charging = ChargingState.Charging;
      nest.status = NestStatus.Charging;
    } else if (command === NestCommand.StopCharging) {
      nest.charging = ChargingState.Idle;
      if (nest.status === NestStatus.Charging) {
        nest.status = NestStatus.Online;
      }
    } else if (command === NestCommand.Takeoff) {
      nest.lid = LidState.Open;
      nest.charging = ChargingState.Idle;
      nest.status = NestStatus.Online;
    } else if (command === NestCommand.Land) {
      nest.lid = LidState.Closed;
      nest.charging = ChargingState.Idle;
      nest.status = NestStatus.Online;
    } else {
      nest.status = NestStatus.Offline;
      nest.charging = ChargingState.Idle;
    }
    nest.mode = WorkMode.Manual;
    nest.updatedAt = Date.now();
    this.persistNests();
    this.appendLog(LogKind.CommandExecuted, nest.name, command);
    return true;
  }

  /**
   * 一键自检：刷新在线设备的心跳时间并统计告警。
   *
   * @returns 自检结果
   */
  runSelfCheck(): SelfCheckResult {
    const result: SelfCheckResult = new SelfCheckResult();
    const now: number = Date.now();
    for (const nest of this.nests) {
      if (nest.status === NestStatus.Online || nest.status === NestStatus.Charging) {
        nest.updatedAt = now;
      }
      if (nest.status === NestStatus.Alarm) {
        result.alarmCount += 1;
      }
    }
    result.deviceCount = this.nests.length;
    this.persistNests();
    this.appendLog(LogKind.SelfCheck, result.deviceCount.toString(), result.alarmCount.toString());
    return result;
  }

  /* ---------------- 设备接入 ---------------- */

  /**
   * 读取设备接入配置。
   *
   * @returns 配置副本
   */
  getLinkConfig(): LinkConfig {
    return this.linkConfig.clone();
  }

  /**
   * 保存设备接入配置。
   *
   * @param config 配置
   */
  saveLinkConfig(config: LinkConfig): void {
    this.linkConfig = config.clone();
    this.store.putString(AppConstants.KEY_LINK_HOST, this.linkConfig.host.trim());
    this.store.putNumber(AppConstants.KEY_LINK_PORT, this.linkConfig.port);
    this.store.putString(AppConstants.KEY_LINK_USER, this.linkConfig.username);
    this.store.putString(AppConstants.KEY_LINK_PASS, this.linkConfig.password);
    this.store.putString(AppConstants.KEY_LINK_DEVICE, this.linkConfig.deviceId.trim());
    this.store.putBoolean(AppConstants.KEY_LINK_AUTO, this.linkConfig.autoConnect);
  }

  /**
   * 应用一次属性上报。
   *
   * 设备 ID 与配置一致时更新对应机巢，否则回退到列表第一台，保证单机巢场景也能联动。
   * 遥测属于高频数据，持久化按 10 秒节流，避免每 3 秒写一次存储。
   *
   * @param snapshot 遥测快照
   * @returns 被更新的机巢 ID；没有可更新对象时返回空串
   */
  applyTelemetry(snapshot: TelemetrySnapshot): string {
    // 优先按报文实际主题里的设备 ID 找人，找不到就自动建档；没有设备 ID 再回退到配置对应的机巢
    const nest: Nest | null = snapshot.deviceId.length > 0
      ? this.ensureNestEntity(snapshot.deviceId)
      : this.resolveLinkedNest();
    if (nest === null) {
      return '';
    }
    if (!Number.isNaN(snapshot.temperature)) {
      nest.temperature = snapshot.temperature;
    }
    if (!Number.isNaN(snapshot.humidity)) {
      nest.humidity = snapshot.humidity;
    }
    if (!Number.isNaN(snapshot.illuminance)) {
      nest.illuminance = snapshot.illuminance;
    }
    if (!Number.isNaN(snapshot.smoke)) {
      nest.smoke = snapshot.smoke;
    }
    if (!Number.isNaN(snapshot.tiltX)) {
      nest.tiltX = snapshot.tiltX;
    }
    if (!Number.isNaN(snapshot.tiltY)) {
      nest.tiltY = snapshot.tiltY;
    }
    if (!Number.isNaN(snapshot.tiltZ)) {
      nest.tiltZ = snapshot.tiltZ;
    }
    if (snapshot.waterLeak >= 0) {
      nest.waterLeak = snapshot.waterLeak === 1;
    }
    if (snapshot.doorMagnet >= 0) {
      nest.doorMagnet = snapshot.doorMagnet === 1;
    }
    if (snapshot.pir >= 0) {
      nest.pir = snapshot.pir === 1;
    }
    if (snapshot.lidOpen >= 0) {
      nest.lid = snapshot.lidOpen === 1 ? LidState.Open : LidState.Closed;
    }
    if (snapshot.charging >= 0) {
      nest.charging = snapshot.charging === 1 ? ChargingState.Charging : ChargingState.Idle;
    }
    if (snapshot.mode.length > 0) {
      nest.mode = snapshot.mode === 'manual' ? WorkMode.Manual : WorkMode.Auto;
    }
    nest.status = nest.charging === ChargingState.Charging ? NestStatus.Charging : NestStatus.Online;
    nest.updatedAt = snapshot.timestamp > 0 ? snapshot.timestamp : Date.now();

    const now: number = Date.now();
    if (now - this.lastTelemetryPersist > 10000) {
      this.lastTelemetryPersist = now;
      this.persistNests();
    }
    return nest.id;
  }

  /**
   * 处理设备上报的告警事件：按类型与级别入库，60 秒内同类型只记一条。
   *
   * @param event 事件
   * @returns 新增的告警；被合并或设备不存在时返回 null
   */
  ingestDeviceEvent(event: DeviceEvent): AlertRecord | null {
    const nest: Nest | null = event.deviceId.length > 0
      ? this.ensureNestEntity(event.deviceId)
      : this.resolveLinkedNest();
    if (nest === null) {
      return null;
    }
    const type: AlertType = AppRepository.alertTypeOfEvent(event.type);
    const time: number = event.time > 0 ? event.time : Date.now();
    for (const existing of this.alerts) {
      if (existing.nestId === nest.id && existing.type === type &&
        Math.abs(time - existing.time) < AppConstants.ALERT_DEDUPE_WINDOW_MS) {
        return null;
      }
    }
    const alert: AlertRecord = new AlertRecord();
    alert.id = this.createId('a');
    alert.nestId = nest.id;
    alert.type = type;
    alert.level = AppRepository.alertLevelOfEvent(event.level, type);
    alert.value = event.value;
    alert.threshold = event.threshold;
    alert.unit = AppRepository.unitOfEvent(type);
    alert.binary = type === AlertType.Water || type === AlertType.Intrusion;
    alert.time = time;
    alert.state = AlertState.Pending;
    alert.read = false;
    this.alerts.unshift(alert);
    if (this.alerts.length > AppConstants.MAX_ALERT_COUNT) {
      this.alerts = this.alerts.slice(0, AppConstants.MAX_ALERT_COUNT);
    }
    this.persistAlerts();
    return alert;
  }

  /**
   * 找到与当前接入配置对应的机巢。
   *
   * @returns 机巢；没有任何机巢时返回 null
   */
  private resolveLinkedNest(): Nest | null {
    const deviceId: string = this.linkConfig.deviceId.trim().toLowerCase();
    if (deviceId.length > 0) {
      for (const nest of this.nests) {
        if (nest.deviceId.trim().toLowerCase() === deviceId) {
          return nest;
        }
      }
    }
    return this.nests.length > 0 ? this.nests[0] : null;
  }

  private static alertTypeOfEvent(raw: string): AlertType {
    const type: string = raw.trim().toLowerCase();
    if (type === 'over_temp' || type === 'temperature' || type === 'over_temperature') {
      return AlertType.Temperature;
    }
    if (type === 'smoke' || type === 'gas') {
      return AlertType.Smoke;
    }
    if (type === 'water_leak' || type === 'water' || type === 'leak') {
      return AlertType.Water;
    }
    if (type === 'tilt' || type === 'fall') {
      return AlertType.Tilt;
    }
    if (type === 'intrusion' || type === 'pir' || type === 'human') {
      return AlertType.Intrusion;
    }
    return AlertType.LidTimeout;
  }

  private static alertLevelOfEvent(raw: string, type: AlertType): AlertLevel {
    const level: string = raw.trim().toLowerCase();
    if (level === 'critical' || level === 'severe' || level === 'fatal') {
      return AlertLevel.Critical;
    }
    if (level === 'warning' || level === 'warn' || level === 'major') {
      return AlertLevel.Warning;
    }
    if (level === 'info' || level === 'minor') {
      return AlertLevel.Info;
    }
    // 设备未给级别时按类型兜底：火情 / 漏水 / 入侵按严重处理
    if (type === AlertType.Smoke || type === AlertType.Water || type === AlertType.Intrusion) {
      return AlertLevel.Critical;
    }
    return AlertLevel.Warning;
  }

  private static unitOfEvent(type: AlertType): string {
    if (type === AlertType.Temperature) {
      return '℃';
    }
    if (type === AlertType.Tilt) {
      return '°';
    }
    return '';
  }

  private readLinkConfig(): LinkConfig {
    const config: LinkConfig = new LinkConfig();
    config.host = this.store.getString(AppConstants.KEY_LINK_HOST, '');
    config.port = this.store.getNumber(AppConstants.KEY_LINK_PORT, 1883);
    config.username = this.store.getString(AppConstants.KEY_LINK_USER, '');
    config.password = this.store.getString(AppConstants.KEY_LINK_PASS, '');
    config.deviceId = this.store.getString(AppConstants.KEY_LINK_DEVICE, '');
    config.autoConnect = this.store.getBoolean(AppConstants.KEY_LINK_AUTO, true);
    return config;
  }

  /* ---------------- 告警 ---------------- */

  /**
   * 告警快照。
   *
   * @returns 告警列表
   */
  listAlerts(): AlertRecord[] {
    const result: AlertRecord[] = [];
    for (const alert of this.alerts) {
      result.push(alert.clone());
    }
    return result;
  }

  /**
   * 标记单条告警已读。
   *
   * @param alertId 告警 ID
   * @returns 是否更新
   */
  markAlertRead(alertId: string): boolean {
    const alert: AlertRecord | null = this.findAlertInternal(alertId);
    if (alert === null || alert.read) {
      return false;
    }
    alert.read = true;
    this.persistAlerts();
    this.appendLog(LogKind.AlertRead, this.nestNameOf(alert.nestId), alert.type);
    return true;
  }

  /**
   * 标记单条告警处理完成。
   *
   * @param alertId 告警 ID
   * @returns 是否更新
   */
  markAlertHandled(alertId: string): boolean {
    const alert: AlertRecord | null = this.findAlertInternal(alertId);
    if (alert === null || alert.state === AlertState.Done) {
      return false;
    }
    alert.state = AlertState.Done;
    alert.read = true;
    this.persistAlerts();
    this.appendLog(LogKind.AlertHandled, this.nestNameOf(alert.nestId), alert.type);
    return true;
  }

  /**
   * 全部标记已读。
   *
   * @returns 更新数量
   */
  markAllAlertsRead(): number {
    let count: number = 0;
    for (const alert of this.alerts) {
      if (!alert.read) {
        alert.read = true;
        count += 1;
      }
    }
    if (count > 0) {
      this.persistAlerts();
      this.appendLog(LogKind.AlertsAllRead, count.toString());
    }
    return count;
  }

  /**
   * 批量删除告警。
   *
   * @param alertIds ID 列表
   * @returns 删除数量
   */
  deleteAlerts(alertIds: string[]): number {
    let removed: number = 0;
    const remain: AlertRecord[] = [];
    for (const alert of this.alerts) {
      if (alertIds.includes(alert.id)) {
        removed += 1;
      } else {
        remain.push(alert);
      }
    }
    if (removed > 0) {
      this.alerts = remain;
      this.persistAlerts();
      this.appendLog(LogKind.AlertsDeleted, removed.toString());
    }
    return removed;
  }

  /* ---------------- 审计日志 ---------------- */

  /**
   * 日志快照。
   *
   * @returns 日志列表
   */
  listLogs(): AuditLog[] {
    const result: AuditLog[] = [];
    for (const log of this.logs) {
      result.push(log.clone());
    }
    return result;
  }

  /** 清空日志。 */
  clearLogs(): void {
    this.logs = [];
    this.persistLogs();
    this.appendLog(LogKind.LogsCleared, this.actor());
  }

  /* ---------------- 内部实现 ---------------- */

  private actor(): string {
    return this.session === null ? 'system' : this.session.username;
  }

  private findAccountInternal(accountId: string): Account | null {
    for (const account of this.accounts) {
      if (account.id === accountId) {
        return account;
      }
    }
    return null;
  }

  private findAccountByUsername(username: string): Account | null {
    const target: string = username.trim().toLowerCase();
    for (const account of this.accounts) {
      if (account.username.toLowerCase() === target) {
        return account;
      }
    }
    return null;
  }

  private findNestInternal(nestId: string): Nest | null {
    for (const nest of this.nests) {
      if (nest.id === nestId) {
        return nest;
      }
    }
    return null;
  }

  private findAlertInternal(alertId: string): AlertRecord | null {
    for (const alert of this.alerts) {
      if (alert.id === alertId) {
        return alert;
      }
    }
    return null;
  }

  private nestNameOf(nestId: string): string {
    const nest: Nest | null = this.findNestInternal(nestId);
    return nest === null ? nestId : nest.name;
  }

  private createSession(account: Account): Session {
    const session: Session = new Session();
    session.accountId = account.id;
    session.username = account.username;
    session.displayName = account.displayName;
    session.role = account.role;
    session.issuedAt = Date.now();
    session.expiresAt = Date.now() + AppConstants.SESSION_DURATION_MS;
    return session;
  }

  private syncSession(account: Account, changed: boolean): void {
    if (!changed || this.session === null || this.session.accountId !== account.id) {
      return;
    }
    this.session.username = account.username;
    this.session.displayName = account.displayName;
    if (this.sessionPersisted) {
      this.persistSession();
    }
  }

  private appendLog(kind: LogKind, first: string = '', second: string = '', third: string = '',
    actor: string = ''): void {
    const log: AuditLog = new AuditLog();
    log.id = this.createId('l');
    log.time = Date.now();
    log.actor = actor.length > 0 ? actor : this.actor();
    log.kind = kind;
    log.firstArgument = first;
    log.secondArgument = second;
    log.thirdArgument = third;
    this.logs.unshift(log);
    if (this.logs.length > AppConstants.MAX_LOG_COUNT) {
      this.logs = this.logs.slice(0, AppConstants.MAX_LOG_COUNT);
    }
    this.persistLogs();
  }

  private createId(prefix: string): string {
    return prefix + Date.now().toString() + Math.floor(Math.random() * 1000).toString();
  }

  private persistLimiter(): void {
    this.store.putNumber(AppConstants.KEY_FAILED_ATTEMPTS, this.failedAttempts);
    this.store.putNumber(AppConstants.KEY_LOCK_UNTIL, this.lockUntil);
  }

  private loadAccounts(): void {
    const raw: string = this.store.getString(AppConstants.KEY_ACCOUNTS, '');
    let loaded: Account[] = [];
    if (raw.length > 0) {
      try {
        const dtos: AccountDto[] = JSON.parse(raw) as AccountDto[];
        for (const dto of dtos) {
          loaded.push(accountFromDto(dto));
        }
      } catch (error) {
        loaded = [];
        Logger.error('Failed to parse accounts', error);
      }
    }
    for (const builtin of createBuiltinAccounts()) {
      let hit: Account | null = null;
      for (const account of loaded) {
        if (account.id === builtin.id || account.username === builtin.username) {
          hit = account;
          break;
        }
      }
      if (hit === null) {
        loaded.push(builtin);
      } else {
        hit.role = builtin.role;
        if (hit.password.length === 0) {
          hit.password = builtin.password;
        }
        if (hit.username.length === 0) {
          hit.username = builtin.username;
        }
      }
    }
    const valid: Account[] = [];
    for (const account of loaded) {
      if (account.username.trim().length === 0 || account.password.length === 0) {
        continue;
      }
      if (account.id.length === 0) {
        account.id = this.createId('u');
      }
      valid.push(account);
    }
    this.accounts = valid;
    this.persistAccounts();
  }

  private loadNests(): void {
    const raw: string = this.store.getString(AppConstants.KEY_NESTS, '');
    if (raw.length === 0) {
      this.nests = createDefaultNests();
      this.persistNests();
      return;
    }
    const loaded: Nest[] = [];
    try {
      const dtos: NestDto[] = JSON.parse(raw) as NestDto[];
      for (const dto of dtos) {
        loaded.push(nestFromDto(dto));
      }
    } catch (error) {
      Logger.error('Failed to parse nests, restoring demo data', error);
      this.nests = createDefaultNests();
      this.persistNests();
      return;
    }
    this.nests = loaded;
    this.migrateDemoBattery();
  }

  /**
   * 兼容旧版本数据：早期演示机巢没有电量字段，按演示值补齐并回写。
   */
  private migrateDemoBattery(): void {
    let changed: boolean = false;
    for (const nest of this.nests) {
      if (nest.battery !== null) {
        continue;
      }
      const demoBattery: number | undefined = DEMO_NEST_BATTERY.get(nest.id);
      if (demoBattery !== undefined) {
        nest.battery = demoBattery;
        changed = true;
      }
    }
    if (changed) {
      this.persistNests();
    }
  }

  private loadAlerts(): void {
    const raw: string = this.store.getString(AppConstants.KEY_ALERTS, '');
    if (raw.length === 0) {
      this.alerts = createDefaultAlerts();
      this.persistAlerts();
      return;
    }
    const loaded: AlertRecord[] = [];
    try {
      const dtos: AlertDto[] = JSON.parse(raw) as AlertDto[];
      for (const dto of dtos) {
        loaded.push(alertFromDto(dto));
      }
    } catch (error) {
      Logger.error('Failed to parse alerts, restoring demo data', error);
      this.alerts = createDefaultAlerts();
      this.persistAlerts();
      return;
    }
    this.alerts = loaded;
  }

  private readLogs(): AuditLog[] {
    const raw: string = this.store.getString(AppConstants.KEY_LOGS, '');
    if (raw.length === 0) {
      return [];
    }
    const loaded: AuditLog[] = [];
    try {
      const dtos: AuditLogDto[] = JSON.parse(raw) as AuditLogDto[];
      for (const dto of dtos) {
        loaded.push(auditLogFromDto(dto));
      }
    } catch (error) {
      Logger.error('Failed to parse logs', error);
    }
    return loaded;
  }

  private restoreSession(): Session | null {
    const raw: string = this.store.getString(AppConstants.KEY_SESSION, '');
    if (raw.length === 0) {
      return null;
    }
    let session: Session | null = null;
    try {
      session = sessionFromDto(JSON.parse(raw) as SessionDto);
    } catch (error) {
      Logger.error('Failed to parse session', error);
    }
    if (session === null || session.username.length === 0 || session.expiresAt <= Date.now()) {
      this.store.remove(AppConstants.KEY_SESSION);
      return null;
    }
    const account: Account | null = this.findAccountInternal(session.accountId);
    if (account === null) {
      this.store.remove(AppConstants.KEY_SESSION);
      return null;
    }
    session.username = account.username;
    session.displayName = account.displayName;
    session.role = account.role;
    this.sessionPersisted = true;
    return session;
  }

  private persistAccounts(): void {
    const dtos: AccountDto[] = [];
    for (const account of this.accounts) {
      dtos.push(accountToDto(account));
    }
    this.store.putString(AppConstants.KEY_ACCOUNTS, JSON.stringify(dtos));
  }

  private persistSession(): void {
    if (this.session === null) {
      return;
    }
    this.store.putString(AppConstants.KEY_SESSION, JSON.stringify(sessionToDto(this.session)));
  }

  private persistNests(): void {
    const dtos: NestDto[] = [];
    for (const nest of this.nests) {
      dtos.push(nestToDto(nest));
    }
    this.store.putString(AppConstants.KEY_NESTS, JSON.stringify(dtos));
  }

  private persistAlerts(): void {
    const dtos: AlertDto[] = [];
    for (const alert of this.alerts) {
      dtos.push(alertToDto(alert));
    }
    this.store.putString(AppConstants.KEY_ALERTS, JSON.stringify(dtos));
  }

  private persistLogs(): void {
    const dtos: AuditLogDto[] = [];
    for (const log of this.logs) {
      dtos.push(auditLogToDto(log));
    }
    this.store.putString(AppConstants.KEY_LOGS, JSON.stringify(dtos));
  }
}
