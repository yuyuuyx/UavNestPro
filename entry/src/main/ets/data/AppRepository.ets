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
import { AlertThresholds } from '../model/AlertThresholds';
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
  LocalNestEdit,
  Nest,
  NestDto,
  nestFromDto,
  NestStatus,
  nestToDto,
  WorkMode
} from '../model/Nest';
import { PreferencesStore } from './PreferencesStore';
import { HistoryPoint } from '../model/NestHistory';
import { DeviceEvent, LinkConfig, TelemetrySnapshot } from '../link/DeviceLink';
import {
  createBuiltinAccounts,
  createDefaultAlerts,
  createDefaultNests,
  DEMO_NEST_BATTERY,
  DEMO_NEST_SMOKE,
  TOURISM_NEST_IDS
} from './SeedData';
import { ThemeMode, themeModeOf } from '../theme/AppTheme';

/** 与开发板（MQTT）相连的机巢：只有链路连接时才在线，数据只来自 MQTT。 */
const LINKED_NEST_ID: string = 'n1';

/** 自检结果。 */
export class SelfCheckResult {
  deviceCount: number = 0;
  alarmCount: number = 0;
}

/** 本地读数对某类阈值告警的判定结果。 */
class ReadingCheck {
  /** 当前读数是否超过阈值。 */
  exceeded: boolean = false;
  /** 当前读数。 */
  value: number = 0;
  /** 当前阈值。 */
  threshold: number = 0;
  /** 展示单位。 */
  unit: string = '';
  /** 超限时使用的告警级别。 */
  level: AlertLevel = AlertLevel.Warning;
  /** 是否为开关量告警。 */
  binary: boolean = false;
}

/**
 * 应用数据仓库。
 *
 * 负责账号、会话、机巢、告警、审计日志与偏好设置的持久化和业务规则，
 * 页面只读取快照并通过本类执行操作。
 */
export class AppRepository {
  private static instance: AppRepository | null = null;
  /** 低电量阈值由告警设置页统一维护。 */
  private static batteryLowThreshold: number = 20;

  private readonly store: PreferencesStore = new PreferencesStore();
  /** 地图页常用机巢 ID，按添加顺序保存。 */
  private favoriteNestIds: string[] = [];
  private accounts: Account[] = [];
  private logs: AuditLog[] = [];
  private nests: Nest[] = [];
  private alerts: AlertRecord[] = [];
  /** 因未处理告警被置为告警状态的机巢；告警全部处理后恢复在线 / 充电。 */
  private alertAlarmNests: Set<string> = new Set<string>();
  /** 01 开发板的 24 小时环境历史，30 分钟一个采样桶，最多 49 条。 */
  private linkedHistoryPoints: HistoryPoint[] = [];
  private lastHistoryPersist: number = 0;
  private session: Session | null = null;
  private sessionPersisted: boolean = false;
  private themeMode: ThemeMode = ThemeMode.Light;
  /** 系统开始安全运行的基准时间。 */
  private safeStartAt: number = 0;
  private thresholds: AlertThresholds = new AlertThresholds();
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
    this.loadAlertThresholds();
    this.loadLinkedHistory();
    this.repairNestCoordinates();
    this.loadFavorites();
    this.loadAlerts();
    this.removeLegacyLinkedAlert();
    this.reconcileBatteryAlerts();
    this.syncAllNestStatuses();
    this.linkConfig = this.readLinkConfig();
    this.logs = this.readLogs();
    this.session = this.restoreSession();
    if (this.logs.length === 0) {
      this.appendLog(LogKind.SystemStarted, '', '', '', 'system');
    }
    this.safeStartAt = this.resolveSafeStartTime();
    Logger.info('Repository initialized.');
  }

  /* ---------------- 偏好设置 ---------------- */

  getThemeMode(): ThemeMode {
    return this.themeMode;
  }

  /**
   * 系统开始安全运行的基准时间。
   *
   * @returns 毫秒时间戳
   */
  getSafeStartTime(): number {
    return this.safeStartAt > 0 ? this.safeStartAt : Date.now();
  }

  /**
   * 读取或初始化安全运行基准时间：优先取持久化值，其次取最早的启动日志。
   *
   * @returns 毫秒时间戳
   */
  private resolveSafeStartTime(): number {
    const stored: number = this.store.getNumber(AppConstants.KEY_SAFE_START, 0);
    if (stored > 0) {
      return stored;
    }
    let earliest: number = Date.now();
    for (const log of this.logs) {
      if (log.kind === LogKind.SystemStarted && log.time > 0) {
        earliest = Math.min(earliest, log.time);
      }
    }
    this.store.putNumber(AppConstants.KEY_SAFE_START, earliest);
    return earliest;
  }

  /**
   * 当前告警阈值。
   *
   * @returns 阈值副本
   */
  getAlertThresholds(): AlertThresholds {
    return this.thresholds.clone();
  }

  /**
   * 保存告警阈值，并同步到所有机巢后重新校核告警。
   *
   * @param thresholds 新阈值
   */
  updateAlertThresholds(thresholds: AlertThresholds): void {
    this.thresholds = thresholds.clone();
    AppRepository.batteryLowThreshold = this.thresholds.batteryLow;
    this.persistAlertThresholds();
    for (const nest of this.nests) {
      nest.tempHigh = this.thresholds.tempHigh;
      nest.smokeLimit = this.thresholds.smokeLimit;
      nest.tiltLimit = this.thresholds.tiltLimit;
    }
    this.persistNests();
    let alertsChanged: boolean = false;
    for (const nest of this.nests) {
      if (this.reconcileNestAlerts(nest)) {
        alertsChanged = true;
      }
    }
    this.reconcileBatteryAlerts();
    if (alertsChanged) {
      this.persistAlerts();
    }
  }

  private loadAlertThresholds(): void {
    const raw: string = this.store.getString(AppConstants.KEY_ALERT_THRESHOLDS, '');
    const thresholds: AlertThresholds = new AlertThresholds();
    if (raw.length > 0) {
      try {
        const dto: AlertThresholds = JSON.parse(raw) as AlertThresholds;
        if (dto.tempHigh !== undefined) {
          thresholds.tempHigh = dto.tempHigh;
        }
        if (dto.smokeLimit !== undefined) {
          thresholds.smokeLimit = dto.smokeLimit;
        }
        if (dto.tiltLimit !== undefined) {
          thresholds.tiltLimit = dto.tiltLimit;
        }
        if (dto.batteryLow !== undefined) {
          thresholds.batteryLow = dto.batteryLow;
        }
      } catch (error) {
        Logger.error('Failed to parse alert thresholds', error);
      }
    }
    this.thresholds = thresholds;
    AppRepository.batteryLowThreshold = thresholds.batteryLow;
  }

  private persistAlertThresholds(): void {
    this.store.putString(AppConstants.KEY_ALERT_THRESHOLDS, JSON.stringify(this.thresholds));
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
    return permissionsOf(this.session === null ? UserRole.Visitor : this.session.role).includes(permission);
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
    account.role = UserRole.Visitor;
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
    if (!this.hasPermission(Permission.ManageUsers)) {
      return AuthResult.failure(AuthError.Forbidden);
    }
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

  /**
   * 修改当前登录账号的昵称与头像。
   *
   * @param displayName 昵称
   * @param avatarUri 头像 URI
   * @returns 是否成功
   */
  updateProfile(displayName: string, avatarUri: string): boolean {
    if (this.session === null) {
      return false;
    }
    const account: Account | null = this.findAccountInternal(this.session.accountId);
    if (account === null) {
      return false;
    }
    account.displayName = displayName.trim();
    account.avatarUri = avatarUri;
    this.persistAccounts();
    this.syncSession(account, true);
    this.appendLog(LogKind.AccountUpdated, account.username, 'profile');
    return true;
  }

  /**
   * 修改当前登录账号的密码。
   *
   * @param oldPassword 原密码
   * @param newPassword 新密码
   * @returns 修改结果
   */
  changePassword(oldPassword: string, newPassword: string): AuthResult {
    if (this.session === null) {
      return AuthResult.failure(AuthError.UserNotFound);
    }
    const account: Account | null = this.findAccountInternal(this.session.accountId);
    if (account === null) {
      return AuthResult.failure(AuthError.UserNotFound);
    }
    if (account.password !== oldPassword) {
      return AuthResult.failure(AuthError.WrongPassword);
    }
    account.password = newPassword;
    this.persistAccounts();
    this.appendLog(LogKind.AccountUpdated, account.username, 'password');
    return AuthResult.success();
  }

  /**
   * 管理员修改其他账号的角色。
   *
   * @param accountId 目标账号 ID
   * @param role 新角色
   * @returns 修改结果
   */
  updateAccountRole(accountId: string, role: UserRole): AuthResult {
    if (!this.hasPermission(Permission.ManageUsers)) {
      return AuthResult.failure(AuthError.Forbidden);
    }
    if (this.session !== null && this.session.accountId === accountId) {
      return AuthResult.failure(AuthError.Forbidden);
    }
    const account: Account | null = this.findAccountInternal(accountId);
    if (account === null) {
      return AuthResult.failure(AuthError.UserNotFound);
    }
    account.role = role;
    this.persistAccounts();
    this.appendLog(LogKind.AccountUpdated, account.username, role);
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
   * 地图页常用机巢 ID。
   *
   * @returns 常用机巢 ID 列表
   */
  listFavoriteNestIds(): string[] {
    return this.favoriteNestIds.slice();
  }

  /**
   * 判断机巢是否已加入常用。
   *
   * @param nestId 机巢 ID
   * @returns 是否常用
   */
  isFavoriteNest(nestId: string): boolean {
    return this.favoriteNestIds.includes(nestId);
  }

  /**
   * 加入 / 移出常用机巢并持久化。
   *
   * @param nestId 机巢 ID
   */
  toggleFavoriteNest(nestId: string): void {
    const index: number = this.favoriteNestIds.indexOf(nestId);
    if (index >= 0) {
      this.favoriteNestIds.splice(index, 1);
    } else {
      if (this.findNestInternal(nestId) === null) {
        return;
      }
      this.favoriteNestIds.push(nestId);
    }
    this.persistFavorites();
  }

  /**
   * 覆盖保存常用机巢（过滤已删除机巢并去重）。
   *
   * @param nestIds 机巢 ID 列表
   */
  setFavoriteNests(nestIds: string[]): void {
    const valid: string[] = [];
    for (const id of nestIds) {
      if (this.findNestInternal(id) !== null && !valid.includes(id)) {
        valid.push(id);
      }
    }
    this.favoriteNestIds = valid;
    this.persistFavorites();
  }

  /**
   * 读取常用机巢，过滤已删除的机巢。
   */
  private loadFavorites(): void {
    const raw: string = this.store.getString(AppConstants.KEY_FAVORITES, '');
    const ids: string[] = [];
    if (raw.length > 0) {
      try {
        const parsed: string[] = JSON.parse(raw) as string[];
        for (const id of parsed) {
          if (typeof id === 'string') {
            ids.push(id);
          }
        }
      } catch (error) {
        Logger.error('Failed to parse favorite nests', error);
      }
    }
    const valid: string[] = [];
    for (const id of ids) {
      if (this.findNestInternal(id) !== null && !valid.includes(id)) {
        valid.push(id);
      }
    }
    this.favoriteNestIds = valid;
    if (valid.length !== ids.length) {
      this.persistFavorites();
    }
  }

  private persistFavorites(): void {
    this.store.putString(AppConstants.KEY_FAVORITES, JSON.stringify(this.favoriteNestIds));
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
      const favoriteCount: number = this.favoriteNestIds.length;
      this.favoriteNestIds = this.favoriteNestIds.filter((id: string) => !nestIds.includes(id));
      if (this.favoriteNestIds.length !== favoriteCount) {
        this.persistFavorites();
      }
      this.alerts = this.alerts.filter((alert: AlertRecord) => !nestIds.includes(alert.nestId));
      this.persistAlerts();
      this.appendLog(LogKind.NestDeleted, removed.toString());
    }
    return removed;
  }

  /**
   * 修改本地演示机巢的读数。
   *
   * 01 与开发板相连，数据由 MQTT 上报，不允许在本地修改。
   * 保存后按新读数对账该机巢的温度 / 烟雾 / 倾角告警，保证告警中心与机巢数据一致。
   *
   * @param nestId 机巢 ID
   * @param temperature 温度
   * @param humidity 湿度
   * @param illuminance 光照
   * @param smoke 烟雾浓度
   * @param battery 电量
   * @returns 是否修改成功
   */
  updateLocalNestReadings(nestId: string, temperature: number, humidity: number, illuminance: number,
    smoke: number, battery: number): boolean {
    if (nestId === LINKED_NEST_ID) {
      return false;
    }
    const nest: Nest | null = this.findNestInternal(nestId);
    if (nest === null) {
      return false;
    }
    nest.temperature = temperature;
    nest.humidity = humidity;
    nest.illuminance = illuminance;
    nest.smoke = smoke;
    nest.battery = battery;
    return this.commitLocalNestEdit(nest);
  }

  /**
   * 修改本地演示机巢的全部可编辑数据。
   *
   * 除环境读数外还包括安防开关量、倾角、充电状态、运行模式、舱盖与在线状态；
   * 保存后统一对账告警与机巢状态。
   *
   * @param edit 编辑数据
   * @returns 是否修改成功
   */
  updateLocalNestData(edit: LocalNestEdit): boolean {
    if (edit.nestId === LINKED_NEST_ID) {
      return false;
    }
    const nest: Nest | null = this.findNestInternal(edit.nestId);
    if (nest === null) {
      return false;
    }
    nest.temperature = edit.temperature;
    nest.humidity = edit.humidity;
    nest.illuminance = edit.illuminance;
    nest.smoke = edit.smoke;
    nest.battery = edit.battery;
    if (edit.tilt !== null) {
      // 只写 X 轴：传感器页会把它显示为单轴「倾角」
      nest.tiltX = edit.tilt;
      nest.tiltY = null;
      nest.tiltZ = null;
    }
    nest.waterLeak = edit.waterLeak;
    nest.doorMagnet = edit.doorMagnet;
    nest.pir = edit.pir;
    this.applyLocalEditStatus(nest, edit);
    return this.commitLocalNestEdit(nest);
  }

  /**
   * 应用编辑数据里的运行状态。
   *
   * 离线时只保存快照；在线时由充电状态推导在线 / 充电中，
   * 已有未处理告警的机巢保持告警状态，等告警对账后再决定是否恢复。
   *
   * @param nest 机巢
   * @param edit 编辑数据
   */
  private applyLocalEditStatus(nest: Nest, edit: LocalNestEdit): void {
    nest.charging = edit.charging;
    nest.mode = edit.mode;
    nest.lid = edit.lid;
    if (!edit.online) {
      nest.status = NestStatus.Offline;
      return;
    }
    if (nest.status === NestStatus.Alarm) {
      return;
    }
    nest.status = edit.charging === ChargingState.Charging ? NestStatus.Charging : NestStatus.Online;
  }

  /**
   * 保存本地机巢编辑结果：持久化读数、对账告警、同步状态。
   *
   * @param nest 机巢
   * @returns 是否保存成功
   */
  private commitLocalNestEdit(nest: Nest): boolean {
    nest.updatedAt = Date.now();
    this.persistNests();
    if (this.reconcileNestAlerts(nest)) {
      this.persistAlerts();
    }
    // 演示数据里存在「状态为告警但没有告警记录」的机巢（如 08）；
    // 手动改值后若已无未处理告警，把它纳入状态恢复流程，避免首页统计与设备列表一直停在告警。
    if (nest.status === NestStatus.Alarm && !this.hasPendingAlert(nest.id)) {
      this.alertAlarmNests.add(nest.id);
    }
    // 告警可能被自动处理，机巢状态需要在告警对账之后再同步一次
    if (this.syncNestStatus(nest)) {
      this.persistNests();
    }
    return true;
  }

  /**
   * 按最新读数同步机巢的阈值告警。
   *
   * 手动修改读数后，告警中心不能继续显示旧的触发值：
   * 仍在超限的未处理告警刷新为当前读数与阈值，恢复到阈值内的自动标记处理完成；
   * 新超限且还没有未处理告警时补一条。离线机巢的数据不参与新增告警判定。
   *
   * @param nest 机巢
   * @returns 告警记录是否有变化
   */
  /**
   * 启动时核对低电量告警：低于阈值补建，电量恢复后自动处理。
   */
  private reconcileBatteryAlerts(): void {
    let changed: boolean = false;
    // 历史版本没有低电量类型，电量告警可能被还原成温度告警，这里按阈值 / 单位纠正
    for (const alert of this.alerts) {
      if (alert.type !== AlertType.Battery && alert.unit === '%' &&
        alert.threshold === AppRepository.batteryLowThreshold) {
        alert.type = AlertType.Battery;
        changed = true;
      }
    }
    // 同一机巢只保留最新一条低电量告警，清理历史重复记录
    const seenNests: Set<string> = new Set<string>();
    const kept: AlertRecord[] = [];
    for (const alert of this.alerts) {
      if (alert.type === AlertType.Battery) {
        if (seenNests.has(alert.nestId)) {
          changed = true;
          continue;
        }
        seenNests.add(alert.nestId);
      }
      kept.push(alert);
    }
    this.alerts = kept;

    for (const nest of this.nests) {
      let latest: AlertRecord | null = null;
      for (const alert of this.alerts) {
        if (alert.nestId === nest.id && alert.type === AlertType.Battery) {
          latest = alert;
          break;
        }
      }
      const pending: AlertRecord | null = latest !== null && latest.state === AlertState.Pending ? latest : null;
      const check: ReadingCheck | null = AppRepository.readingCheckOf(nest, AlertType.Battery);
      if (check !== null && check.exceeded) {
        if (latest === null) {
          this.appendReadingAlert(nest, AlertType.Battery, check);
          changed = true;
        } else if (pending !== null &&
          (pending.value !== check.value || pending.threshold !== check.threshold)) {
          pending.value = check.value;
          pending.threshold = check.threshold;
          changed = true;
        }
      } else if (pending !== null) {
        pending.state = AlertState.Done;
        pending.read = true;
        pending.handledBy = '系统';
        changed = true;
      }
    }
    if (changed) {
      this.persistAlerts();
    }
  }

  private reconcileNestAlerts(nest: Nest): boolean {
    let changed: boolean = false;
    const pendingTypes: Set<AlertType> = new Set<AlertType>();
    for (const alert of this.alerts) {
      if (alert.nestId !== nest.id || alert.state !== AlertState.Pending) {
        continue;
      }
      const check: ReadingCheck | null = AppRepository.readingCheckOf(nest, alert.type);
      if (check === null) {
        continue;
      }
      pendingTypes.add(alert.type);
      if (!check.exceeded) {
        alert.state = AlertState.Done;
        alert.read = true;
        alert.handledBy = '系统';
        changed = true;
      } else if (alert.value !== check.value || alert.threshold !== check.threshold ||
        alert.unit !== check.unit || alert.binary !== check.binary) {
        alert.value = check.value;
        alert.threshold = check.threshold;
        alert.unit = check.unit;
        alert.binary = check.binary;
        changed = true;
      }
    }
    // 离线机巢不接收实时数据，手动改值只刷新既有告警，不新增
    if (nest.status === NestStatus.Offline) {
      return changed;
    }
    const types: AlertType[] = [AlertType.Temperature, AlertType.Smoke, AlertType.Tilt, AlertType.Water,
      AlertType.Intrusion, AlertType.Battery];
    for (const type of types) {
      if (pendingTypes.has(type)) {
        continue;
      }
      const check: ReadingCheck | null = AppRepository.readingCheckOf(nest, type);
      if (check === null || !check.exceeded) {
        continue;
      }
      this.appendReadingAlert(nest, type, check);
      changed = true;
    }
    return changed;
  }

  /**
   * 按机巢当前读数判定某类阈值告警。
   *
   * @param nest 机巢
   * @param type 告警类型
   * @returns 判定结果；该类型没有读数时返回 null
   */
  private static readingCheckOf(nest: Nest, type: AlertType): ReadingCheck | null {
    const check: ReadingCheck = new ReadingCheck();
    if (type === AlertType.Temperature) {
      if (nest.temperature === null) {
        return null;
      }
      check.value = nest.temperature;
      check.threshold = nest.tempHigh;
      check.unit = '℃';
      check.level = AlertLevel.Warning;
      check.exceeded = nest.temperature > nest.tempHigh;
      return check;
    }
    if (type === AlertType.Smoke) {
      if (nest.smoke === null) {
        return null;
      }
      check.value = nest.smoke;
      check.threshold = nest.smokeLimit;
      check.unit = '';
      check.level = AlertLevel.Critical;
      check.exceeded = nest.smoke > nest.smokeLimit;
      return check;
    }
    if (type === AlertType.Tilt) {
      const tilt: number | null = AppRepository.tiltOf(nest);
      if (tilt === null) {
        return null;
      }
      check.value = tilt;
      check.threshold = nest.tiltLimit;
      check.unit = '°';
      check.level = AlertLevel.Warning;
      check.exceeded = tilt > nest.tiltLimit;
      return check;
    }
    if (type === AlertType.Water) {
      if (nest.waterLeak === null) {
        return null;
      }
      check.binary = true;
      check.value = nest.waterLeak ? 1 : 0;
      check.threshold = 1;
      check.unit = '';
      check.level = AlertLevel.Critical;
      check.exceeded = nest.waterLeak && nest.waterEnabled;
      return check;
    }
    if (type === AlertType.Intrusion) {
      if (nest.pir === null) {
        return null;
      }
      check.binary = true;
      check.value = nest.pir ? 1 : 0;
      check.threshold = 1;
      check.unit = '';
      check.level = AlertLevel.Critical;
      check.exceeded = nest.pir;
      return check;
    }
    if (type === AlertType.Battery) {
      // 0 通常表示设备尚未上报电量，不能当作低电量告警
      if (nest.battery === null || nest.battery <= 0) {
        return null;
      }
      check.value = nest.battery;
      check.threshold = AppRepository.batteryLowThreshold;
      check.unit = '%';
      check.level = AlertLevel.Warning;
      check.exceeded = nest.battery <= AppRepository.batteryLowThreshold;
      return check;
    }
    return null;
  }

  /**
   * 取机巢三轴倾角绝对值中的最大值。
   *
   * @param nest 机巢
   * @returns 最大倾角；三轴都没有读数时返回 null
   */
  private static tiltOf(nest: Nest): number | null {
    let maximum: number = 0;
    let hasReading: boolean = false;
    if (nest.tiltX !== null) {
      maximum = Math.abs(nest.tiltX);
      hasReading = true;
    }
    if (nest.tiltY !== null) {
      const y: number = Math.abs(nest.tiltY);
      if (!hasReading || y > maximum) {
        maximum = y;
      }
      hasReading = true;
    }
    if (nest.tiltZ !== null) {
      const z: number = Math.abs(nest.tiltZ);
      if (!hasReading || z > maximum) {
        maximum = z;
      }
      hasReading = true;
    }
    return hasReading ? maximum : null;
  }

  /**
   * 新增一条由本地读数触发的告警。
   *
   * @param nest 机巢
   * @param type 告警类型
   * @param check 判定结果
   */
  private appendReadingAlert(nest: Nest, type: AlertType, check: ReadingCheck): void {
    const alert: AlertRecord = new AlertRecord();
    alert.id = this.createId('a');
    alert.nestId = nest.id;
    alert.type = type;
    alert.level = check.level;
    alert.value = check.value;
    alert.threshold = check.threshold;
    alert.unit = check.unit;
    alert.binary = check.binary;
    alert.time = Date.now();
    alert.state = AlertState.Pending;
    alert.read = false;
    this.alerts.unshift(alert);
    if (this.alerts.length > AppConstants.MAX_ALERT_COUNT) {
      this.alerts = this.alerts.slice(0, AppConstants.MAX_ALERT_COUNT);
    }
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
    const linked: boolean = nest.id === LINKED_NEST_ID;
    const originalStatus: NestStatus = nest.status;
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
      // 降落只落到升起的台面上，舱盖保持开启，收舱合盖需单独下发关舱
      nest.lid = LidState.Open;
      nest.charging = ChargingState.Idle;
      nest.status = NestStatus.Online;
    } else {
      nest.status = NestStatus.Offline;
      nest.charging = ChargingState.Idle;
    }
    if (linked) {
      // 01 的在线状态只由 MQTT 链路决定，本地指令不伪造在线
      nest.status = originalStatus;
    }
    this.syncNestStatus(nest);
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
    // 开发板固定对应 01 机巢；不按报文设备 ID 另建新机巢，避免出现第二台“开发板机巢”
    const nest: Nest | null = this.findNestInternal(LINKED_NEST_ID);
    if (nest === null) {
      return '';
    }
    // 同步开发板编码：优先用报文里的 code / device_code，缺失时退回主题设备 ID
    const boardCode: string = (snapshot.deviceCode.length > 0 ? snapshot.deviceCode : snapshot.deviceId).trim();
    if (boardCode.length > 0 && nest.deviceId !== boardCode) {
      nest.deviceId = boardCode;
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
    if (this.hasPendingAlert(nest.id)) {
      nest.status = NestStatus.Alarm;
    }
    nest.updatedAt = snapshot.timestamp > 0 ? snapshot.timestamp : Date.now();
    this.recordLinkedHistory(nest);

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
    // 开发板事件按接入配置的 deviceId 归到 01，避免另建一台“开发板机巢”
    let nest: Nest | null = null;
    if (event.deviceId.length > 0 && event.deviceId === this.linkConfig.deviceId) {
      nest = this.findNestInternal(LINKED_NEST_ID);
    } else if (event.deviceId.length > 0) {
      nest = this.ensureNestEntity(event.deviceId);
    } else {
      nest = this.resolveLinkedNest();
    }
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
    if (this.syncNestStatus(nest)) {
      this.persistNests();
    }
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
    if (type === 'battery' || type === 'low_battery' || type === 'lowpower') {
      return AlertType.Battery;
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
    if (type === AlertType.Battery) {
      return '%';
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
   * 是否存在未处理告警。
   *
   * @param nestId 机巢 ID
   * @returns 存在待处理告警时为 true
   */
  private hasPendingAlert(nestId: string): boolean {
    for (const alert of this.alerts) {
      if (alert.nestId === nestId && alert.state === AlertState.Pending) {
        return true;
      }
    }
    return false;
  }

  /**
   * 按未处理告警同步单台机巢状态。
   *
   * 有待处理告警的在线 / 充电机巢统一显示为告警；告警全部处理完后，
   * 仅恢复因告警被置为告警状态的机巢，避免误改设备自身上报的告警。
   *
   * @param nest 机巢
   * @returns 状态是否变化
   */
  private syncNestStatus(nest: Nest): boolean {
    // 01 是 MQTT 开发板设备，在线状态只由链路连接决定，不被演示告警改写
    if (nest.id === LINKED_NEST_ID) {
      return false;
    }
    if (nest.status === NestStatus.Offline) {
      return false;
    }
    const before: NestStatus = nest.status;
    if (this.hasPendingAlert(nest.id)) {
      nest.status = NestStatus.Alarm;
      this.alertAlarmNests.add(nest.id);
    } else if (this.alertAlarmNests.has(nest.id)) {
      this.alertAlarmNests.delete(nest.id);
      nest.status = nest.charging === ChargingState.Charging ? NestStatus.Charging : NestStatus.Online;
    }
    return nest.status !== before;
  }

  /**
   * 全量同步机巢状态，状态变化时回写持久化数据。
   *
   * @returns 是否有状态变化
   */
  private syncAllNestStatuses(): boolean {
    let changed: boolean = false;
    for (const nest of this.nests) {
      if (this.syncNestStatus(nest)) {
        changed = true;
      }
    }
    if (changed) {
      this.persistNests();
    }
    return changed;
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
    alert.handledBy = this.handlerName();
    this.persistAlerts();
    this.syncAllNestStatuses();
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
      this.syncAllNestStatuses();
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

  /**
   * 记录一条 MQTT 连接或收发日志。
   *
   * @param kind 日志类型
   * @param first 主题或地址
   * @param second 摘要
   * @param third 原始报文
   */
  recordMqttLog(kind: LogKind, first: string, second: string, third: string = ''): void {
    this.appendLog(kind, first, second, third, 'MQTT');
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

  /**
   * 告警处理人展示名：优先显示昵称，没有昵称时用账号名。
   *
   * @returns 处理人
   */
  private handlerName(): string {
    if (this.session === null) {
      return '系统';
    }
    return this.session.displayName.length > 0 ? this.session.displayName : this.session.username;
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
    session.avatarUri = account.avatarUri;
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
    this.session.avatarUri = account.avatarUri;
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
    this.migrateTourismNests();
    this.migrateDemoBattery();
    this.migrateDemoSmoke();
  }

  /**
   * 兼容旧版本数据：把新增的西安旅游景点机巢补进已有设备列表。
   *
   * 只补充缺失的景点机巢，不覆盖用户已修改的设备数据。
   */
  private migrateTourismNests(): void {
    const existingIds: Set<string> = new Set<string>();
    for (const nest of this.nests) {
      existingIds.add(nest.id);
    }
    const defaults: Nest[] = createDefaultNests();
    const missing: Nest[] = [];
    for (const nest of defaults) {
      if (TOURISM_NEST_IDS.includes(nest.id) && !existingIds.has(nest.id)) {
        missing.push(nest);
      }
    }
    if (missing.length === 0) {
      return;
    }
    this.nests = this.nests.concat(missing);
    this.persistNests();
  }

  /**
   * 兼容旧版本数据：早期演示机巢没有烟雾字段，按演示值补齐并回写。
   */
  private migrateDemoSmoke(): void {
    let changed: boolean = false;
    for (const nest of this.nests) {
      if (nest.smoke !== null) {
        continue;
      }
      const demoSmoke: number | undefined = DEMO_NEST_SMOKE.get(nest.id);
      if (demoSmoke !== undefined) {
        nest.smoke = demoSmoke;
        changed = true;
      }
    }
    if (changed) {
      this.persistNests();
    }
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

  /**
   * 移除旧版本给 01 预置的演示水浸告警，避免开发板未连接时把 01 显示成告警。
   */
  private removeLegacyLinkedAlert(): void {
    const before: number = this.alerts.length;
    this.alerts = this.alerts.filter((alert: AlertRecord) =>
      !(alert.nestId === LINKED_NEST_ID && alert.id === 'a3'));
    if (this.alerts.length !== before) {
      this.persistAlerts();
    }
  }

  /**
   * 设置 MQTT 开发板机巢的在线状态。
   *
   * 连接后在线（充电中则显示充电中），断开后离线；离线期间不接收遥测数据。
   *
   * @param connected 链路是否已连接
   */
  setLinkedNestConnected(connected: boolean): void {
    const nest: Nest | null = this.findNestInternal(LINKED_NEST_ID);
    if (nest === null) {
      return;
    }
    if (connected) {
      if (this.hasPendingAlert(nest.id)) {
        nest.status = NestStatus.Alarm;
      } else {
        nest.status = nest.charging === ChargingState.Charging ? NestStatus.Charging : NestStatus.Online;
      }
    } else {
      nest.status = NestStatus.Offline;
    }
    this.persistNests();
  }

  /**
   * 01 是否有开发板上报记录。
   *
   * @returns 有历史 / 已收到过遥测时为 true
   */
  hasLinkedReadings(): boolean {
    return this.linkedHistoryPoints.length > 0;
  }

  /**
   * 01 最新一条开发板读数；没有上报时返回 null。
   *
   * @returns 最新采样点
   */
  latestLinkedReading(): HistoryPoint | null {
    if (this.linkedHistoryPoints.length === 0) {
      return null;
    }
    return this.linkedHistoryPoints[this.linkedHistoryPoints.length - 1].clone();
  }

  /**
   * 01 开发板最近 24 小时的环境历史（30 分钟一个采样桶）。
   *
   * @returns 按时间升序排列的历史点
   */
  linkedHistory(): HistoryPoint[] {
    const result: HistoryPoint[] = [];
    for (const point of this.linkedHistoryPoints) {
      result.push(point.clone());
    }
    return result;
  }

  /**
   * 记录一次 01 的开发板上报；同一 30 分钟桶内保留最新值。
   *
   * @param nest 01 机巢
   */
  private recordLinkedHistory(nest: Nest): void {
    const now: number = Date.now();
    const bucket: number = Math.floor(now / AppConstants.HISTORY_BUCKET_MS) * AppConstants.HISTORY_BUCKET_MS;
    const point: HistoryPoint = new HistoryPoint();
    point.time = bucket;
    point.temperature = nest.temperature ?? 0;
    point.humidity = nest.humidity ?? 0;
    point.illuminance = nest.illuminance ?? 0;
    point.smoke = nest.smoke ?? 0;
    point.battery = nest.battery ?? 0;

    let newBucket: boolean = false;
    const lastIndex: number = this.linkedHistoryPoints.length - 1;
    if (lastIndex >= 0 && this.linkedHistoryPoints[lastIndex].time === bucket) {
      this.linkedHistoryPoints[lastIndex] = point;
    } else {
      this.linkedHistoryPoints.push(point);
      newBucket = true;
    }

    const cutoff: number = now - AppConstants.HISTORY_WINDOW_MS;
    while (this.linkedHistoryPoints.length > 0 && this.linkedHistoryPoints[0].time < cutoff) {
      this.linkedHistoryPoints.shift();
    }
    if (this.linkedHistoryPoints.length > AppConstants.HISTORY_MAX_POINTS) {
      this.linkedHistoryPoints = this.linkedHistoryPoints.slice(
        this.linkedHistoryPoints.length - AppConstants.HISTORY_MAX_POINTS);
    }
    if (newBucket || now - this.lastHistoryPersist >= 30000) {
      this.lastHistoryPersist = now;
      this.persistLinkedHistory();
    }
  }

  private loadLinkedHistory(): void {
    const raw: string = this.store.getString(AppConstants.KEY_HISTORY_LINKED, '');
    if (raw.length === 0) {
      return;
    }
    try {
      const rows: number[][] = JSON.parse(raw) as number[][];
      const cutoff: number = Date.now() - AppConstants.HISTORY_WINDOW_MS;
      const points: HistoryPoint[] = [];
      for (const row of rows) {
        if (row.length < 6 || row[0] < cutoff) {
          continue;
        }
        const point: HistoryPoint = new HistoryPoint();
        point.time = row[0];
        point.temperature = row[1];
        point.humidity = row[2];
        point.illuminance = row[3];
        point.smoke = row[4];
        point.battery = row[5];
        points.push(point);
      }
      points.sort((first: HistoryPoint, second: HistoryPoint): number => first.time - second.time);
      this.linkedHistoryPoints = points.length > AppConstants.HISTORY_MAX_POINTS
        ? points.slice(points.length - AppConstants.HISTORY_MAX_POINTS) : points;
    } catch (error) {
      Logger.error('Failed to load linked history', error);
    }
  }

  private persistLinkedHistory(): void {
    const rows: number[][] = [];
    for (const point of this.linkedHistoryPoints) {
      rows.push([point.time, point.temperature, point.humidity, point.illuminance, point.smoke, point.battery]);
    }
    this.store.putString(AppConstants.KEY_HISTORY_LINKED, JSON.stringify(rows));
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
    session.avatarUri = account.avatarUri;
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
