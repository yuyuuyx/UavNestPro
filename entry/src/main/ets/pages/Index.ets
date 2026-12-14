import { BusinessError, emitter } from '@kit.BasicServicesKit';
import { scanBarcode } from '@kit.ScanKit';
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { ColorMetrics, KeyboardAvoidMode, window } from '@kit.ArkUI';
import { AuthResult } from '../model/Auth';
import { AlertRecord } from '../model/Alert';
import { AuditLog, LogKind } from '../model/AuditLog';
import { NestCommand } from '../model/Command';
import { LocalNestEdit, Nest, WorkMode } from '../model/Nest';
import { Account, Permission, Session, UserRole } from '../model/User';
import { AppConstants } from '../common/AppConstants';
import { AppMaterial } from '../common/AppMaterial';
import { alertTypeText } from '../common/Formatters';
import { Logger } from '../common/Logger';
import { WindowChrome } from '../common/WindowChrome';
import { AppRepository } from '../data/AppRepository';
import { mediaquery } from '@kit.ArkUI';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';
import { AppToast } from '../components/AppToast';
import { MainShell } from '../views/shell/MainShell';
import { LoginSheet } from '../views/auth/LoginSheet';
import { AddNestSheet } from '../views/dialogs/AddNestSheet';
import { EditAccountDialog } from '../views/dialogs/EditAccountDialog';
import { NestDetailPage } from '../views/detail/NestDetailPage';
import { SensorDetailPage } from '../views/detail/SensorDetailPage';
import { EnvTrendPage } from '../views/home/EnvTrendPage';
import { NoticePage } from '../views/home/NoticePage';
import { NestListPage } from '../views/home/NestListPage';
import { EditNestDataPage } from '../views/profile/EditNestDataPage';
import { AlertSettingsPage } from '../views/profile/AlertSettingsPage';
import { ProfileEditPage } from '../views/profile/ProfileEditPage';
import { AccountSecurityPage } from '../views/profile/AccountSecurityPage';
import { SelfCheckDialog } from '../views/diagnostics/SelfCheckDialog';
import { AlertRecordsPage } from '../views/alerts/AlertRecordsPage';
import { AlertTimelinePage } from '../views/alerts/AlertTimelinePage';
import { AlertScope } from '../viewmodel/AlertStats';
import { HomeFilter } from '../viewmodel/NestFilter';
import { LinkSettingsPage } from '../views/link/LinkSettingsPage';
import { DeviceEvent, DeviceLink, LinkConfig, TelemetrySnapshot } from '../link/DeviceLink';
import { MqttState } from '../link/MqttClient';
import { MqttLogEntry } from '../link/MqttLog';
import { LogsPage } from '../views/logs/LogsPage';
import { UsersPage } from '../views/users/UsersPage';

/**
 * 应用根页面。
 *
 * 负责会话、全局数据快照、窗口安全区与全屏浮层的编排；具体界面由各 Tab / Page 组件实现。
 */
@Entry
@Component
struct Index {
  @StorageLink('themeMode') themeMode: string = ThemeMode.Light;
  @StorageLink('alertRevision') alertRevision: number = 0;
  /** 机巢数据版本号：每轮快照递增，列表卡片据此就地刷新，不重建卡片。 */
  @StorageLink('dataRevision') dataRevision: number = 0;

  @State private signedIn: boolean = false;
  @State private username: string = '';
  @State private displayName: string = '';
  @State private avatarUri: string = '';
  @State private role: UserRole = UserRole.Visitor;
  @State private nests: Nest[] = [];
  @State private alerts: AlertRecord[] = [];
  @State private logs: AuditLog[] = [];
  /** MQTT 实时日志，仅保留当前会话最近 50 条。 */
  @State private mqttLogs: MqttLogEntry[] = [];
  @State private accounts: Account[] = [];
  @State private notificationsEnabled: boolean = true;
  @State private followSystemTheme: boolean = true;
  /** 返回时请求主界面回到首页。 */
  @State private homeRequest: number = 0;
  /** 主界面当前页签，0 = 首页。 */
  @State private currentTab: number = 0;
  @StorageLink('mainSearchMode') private searchMode: boolean = false;
  @StorageLink('searchFieldFocused') private searchFocused: boolean = false;
  @StorageLink('subSearchOpen') private subSearchOpen: boolean = false;
  @StorageLink('subSearchCloseTick') private subSearchCloseTick: number = 0;
  @State private exitDialogOpen: boolean = false;

  @State @Watch('onOverlayVisibilityChanged') private loginVisible: boolean = false;
  @State private wide: boolean = false;
  private wideListener: mediaquery.MediaQueryListener = mediaquery.matchMediaSync('(min-width: 600vp)');
  @State @Watch('onOverlayVisibilityChanged') private addNestVisible: boolean = false;
  @State private detailNestId: string = '';
  @State private logsVisible: boolean = false;
  @State private usersVisible: boolean = false;
  @State @Watch('onOverlayVisibilityChanged') private editAccountId: string = '';
  /** 环境趋势页是否打开。 */
  @State private envTrendVisible: boolean = false;
  /** 「了解更多」警方提示海报是否打开。 */
  @State @Watch('onOverlayVisibilityChanged') private noticeVisible: boolean = false;
  /** 按状态筛选的设备列表页是否打开。 */
  @State private nestListVisible: boolean = false;
  @State private nestListFilter: HomeFilter = HomeFilter.All;
  /** 设备列表是否处于「添加常用机巢」模式：点击即切换常用。 */
  @State private nestListPickMode: boolean = false;
  /** 本地机巢数据编辑页是否打开。 */
  @State private editDataVisible: boolean = false;
  /** 一键自检进度窗口是否打开。 */
  @State private selfCheckVisible: boolean = false;
  /** 独立告警记录页是否打开。 */
  @State private alertRecordsVisible: boolean = false;
  @State private timelineVisible: boolean = false;
  @State private alertSettingsVisible: boolean = false;
  @State private profileEditVisible: boolean = false;
  @State private accountSecurityVisible: boolean = false;
  /** 告警记录页进入时使用的筛选范围。 */
  @State private alertScope: AlertScope = AlertScope.All;
  /** 地图页常用机巢。 */
  @State private favoriteIds: string[] = [];
  @State private commandResult: string = '';
  @State private commandResultIsError: boolean = false;
  /** 已受理并下发的指令令牌（指令 + 时间戳），供三维视图同步动画。 */
  @State private issuedCommand: string = '';
  @State private toastMessage: string = '';
  /** 设备接入状态与配置。 */
  @State private linkText: string = 'MQTT 未连接';
  @State private linkError: string = '';
  /** 最近一次数据同步时间，用于首页运行动态。 */
  @State private lastSyncAt: number = 0;
  @State private linkConfig: LinkConfig = new LinkConfig();
  @State private linkVisible: boolean = false;
  @State private sensorsVisible: boolean = false;
  /**
   * 当前详情页对应的机巢快照。
   *
   * 详情页与传感器页都直接读这个状态：若改成在 build 里调 currentNest()，
   * ArkUI 追踪不到对 nests 的依赖，页面打开后就再也不会跟着遥测刷新。
   */
  @State private focusedNest: Nest = new Nest();

  private readonly repository: AppRepository = AppRepository.getInstance();
  private readonly link: DeviceLink = new DeviceLink();
  private toastTimer: number = -1;
  private loginTimer: number = -1;
  /** 遥测刷新节流，避免每 3 秒多次重建快照。 */
  private lastTelemetrySync: number = 0;
  /** MQTT 链路是否已连接：01 只有连接时才在线并接收数据。 */
  private linkConnected: boolean = false;

  aboutToAppear(): void {
    this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    this.wide = this.wideListener.matches;
    this.wideListener.on('change', this.onWideChange);
    this.themeMode = this.repository.getThemeMode();
    this.notificationsEnabled = this.repository.isNotificationEnabled();
    this.followSystemTheme = !this.repository.isThemeManuallySet();
    this.syncData();
    this.applyWindowTheme(this.themeMode === ThemeMode.Dark);
    this.startLink();
    emitter.on({ eventId: AppConstants.EVENT_SYSTEM_THEME_CHANGED }, () => this.onSystemThemeChanged());
    if (!this.signedIn) {
      this.loginTimer = setTimeout(() => this.showLogin(), 160);
    }
  }

  aboutToDisappear(): void {
    emitter.off(AppConstants.EVENT_SYSTEM_THEME_CHANGED);
    this.wideListener.off('change', this.onWideChange);
    if (this.toastTimer !== -1) {
      clearTimeout(this.toastTimer);
      this.toastTimer = -1;
    }
    if (this.loginTimer !== -1) {
      clearTimeout(this.loginTimer);
      this.loginTimer = -1;
    }
  }

  onPageShow(): void {
    // 从后台或其它页面回到根页面时，窗口避让区可能已经变化，重新对齐一次
    WindowChrome.getInstance().refresh();
    if (this.signedIn) {
      this.syncData();
    }
  }

  onBackPress(): boolean {
    if (this.searchFocused) {
      this.getUIContext().getFocusController().clearFocus();
      this.searchFocused = false;
      return true;
    }
    if (this.searchMode) {
      this.searchMode = false;
      return true;
    }
    if (this.subSearchOpen) {
      this.subSearchCloseTick += 1;
      return true;
    }
    if (this.selfCheckVisible) {
      this.selfCheckVisible = false;
      this.requestHome();
      return true;
    }
    if (this.editDataVisible) {
      this.editDataVisible = false;
      return true;
    }
    if (this.linkVisible) {
      this.linkVisible = false;
      return true;
    }
    if (this.sensorsVisible) {
      this.sensorsVisible = false;
      return true;
    }
    if (this.envTrendVisible) {
      this.envTrendVisible = false;
      this.requestHome();
      return true;
    }
    if (this.noticeVisible) {
      this.noticeVisible = false;
      this.requestHome();
      return true;
    }
    if (this.loginVisible) {
      this.hideLogin();
      this.requestHome();
      return true;
    }
    if (this.addNestVisible) {
      this.addNestVisible = false;
      this.requestHome();
      return true;
    }
    if (this.editAccountId.length > 0) {
      this.editAccountId = '';
      return true;
    }
    if (this.detailNestId.length > 0) {
      this.closeDetail();
      return true;
    }
    if (this.alertRecordsVisible) {
      this.alertRecordsVisible = false;
      this.requestHome();
      return true;
    }
    if (this.timelineVisible) {
      this.timelineVisible = false;
      this.requestHome();
      return true;
    }
    if (this.alertSettingsVisible) {
      this.alertSettingsVisible = false;
      return true;
    }
    if (this.profileEditVisible) {
      this.profileEditVisible = false;
      return true;
    }
    if (this.accountSecurityVisible) {
      this.accountSecurityVisible = false;
      return true;
    }
    if (this.nestListVisible) {
      this.nestListVisible = false;
      this.requestHome();
      return true;
    }
    if (this.logsVisible) {
      this.logsVisible = false;
      return true;
    }
    if (this.usersVisible) {
      this.usersVisible = false;
      return true;
    }
    if (this.currentTab !== 0) {
      this.requestHome();
      return true;
    }
    this.confirmExit();
    return true;
  }

  private requestHome(): void {
    this.homeRequest += 1;
  }

  /** 首页返回二次确认，确认后退出应用。 */
  private confirmExit(): void {
    this.exitDialogOpen = true;
    this.getUIContext().showAlertDialog({
      title: '退出应用',
      message: '确定要退出机巢吗？',
      systemMaterial: AppMaterial.dialog(),
      autoCancel: false,
      primaryButton: {
        value: '取消',
        action: () => {
          this.exitDialogOpen = false;
        }
      },
      secondaryButton: {
        value: '退出',
        fontColor: this.scheme().danger,
        action: () => {
          this.exitDialogOpen = false;
          const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
          context.terminateSelf();
        }
      }
    });
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  /* ---------------- 窗口与安全区 ---------------- */

  /**
   * 全屏遮罩显隐。
   *
   * 登录、添加机巢、账号编辑都会压暗页面，此时系统栏前景切浅色，保证时间与电量可读。
   */
  private onWideChange = (result: mediaquery.MediaQueryResult): void => {
    this.wide = result.matches;
  };

  private onOverlayVisibilityChanged(): void {
    const dimmed: boolean = this.loginVisible || this.addNestVisible || this.editAccountId.length > 0 ||
      this.noticeVisible;
    WindowChrome.getInstance().setDimmed(dimmed);
  }

  private onSystemThemeChanged(): void {
    this.themeMode = this.repository.getThemeMode();
    this.applyWindowTheme(this.themeMode === ThemeMode.Dark);
  }

  /* ---------------- 数据同步 ---------------- */

  private syncData(): void {
    this.nests = this.repository.listNests();
    // 机巢快照已更新：递增版本号，列表卡片就地刷新读数，不重建整张卡片
    this.dataRevision = this.dataRevision + 1;
    this.alerts = this.repository.listAlerts();
    // 告警变化立即通知概览页，避免四张统计卡等待轮询才更新
    this.alertRevision = this.alertRevision + 1;
    this.logs = this.repository.listLogs();
    this.accounts = this.repository.listAccounts();
    this.favoriteIds = this.repository.listFavoriteNestIds();
    this.notificationsEnabled = this.repository.isNotificationEnabled();
    this.followSystemTheme = !this.repository.isThemeManuallySet();
    const session: Session | null = this.repository.currentSession();
    this.signedIn = session !== null;
    if (session !== null) {
      this.username = session.username;
      this.displayName = session.displayName;
      this.avatarUri = session.avatarUri;
      this.role = session.role;
    } else {
      this.username = '';
      this.displayName = '';
      this.avatarUri = '';
      this.role = UserRole.Visitor;
    }
    this.lastSyncAt = Date.now();
    this.refreshFocusedNest();
  }

  /**
   * 刷新详情页快照。
   *
   * 每次数据同步都换一个新对象，保证 @State 变化能把实时数据推到详情页与传感器页。
   */
  private refreshFocusedNest(): void {
    const nest: Nest | null = this.repository.findNest(this.detailNestId);
    this.focusedNest = nest === null ? new Nest() : nest;
  }

  /* ---------------- 登录 / 注册 / 退出 ---------------- */

  private showLogin(): void {
    if (this.loginVisible) {
      return;
    }
    this.getUIContext().animateTo({ duration: 280, curve: Curve.EaseOut }, () => {
      this.loginVisible = true;
    });
  }

  private hideLogin(): void {
    if (!this.loginVisible) {
      return;
    }
    this.getUIContext().animateTo({ duration: 220, curve: Curve.EaseIn }, () => {
      this.loginVisible = false;
    });
  }

  private handleLogin(username: string, password: string, remember: boolean): AuthResult {
    const result: AuthResult = this.repository.authenticate(username, password, remember);
    if (!result.isSuccess()) {
      return result;
    }
    this.syncData();
    const name: string = this.displayName.length > 0 ? this.displayName : this.username;
    this.toast('欢迎回来，' + name);
    setTimeout(() => this.hideLogin(), 120);
    return result;
  }

  private handleRegister(username: string, password: string): AuthResult {
    const result: AuthResult = this.repository.register(username, password);
    if (result.isSuccess()) {
      this.accounts = this.repository.listAccounts();
    }
    return result;
  }

  private confirmSignOut(): void {
    this.getUIContext().showAlertDialog({
      title: '退出登录',
      systemMaterial: AppMaterial.dialog(),
      transition: this.dialogTransition(),
      message: '退出后需要重新登录才能查看机巢数据，确定退出吗？',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '退出登录',
        fontColor: this.scheme().danger,
        action: () => this.signOut()
      }
    });
  }

  private signOut(): void {
    this.repository.signOut();
    this.signedIn = false;
    this.username = '';
    this.displayName = '';
      this.avatarUri = '';
    this.role = UserRole.Visitor;
    this.nests = [];
    this.alerts = [];
    this.logs = [];
    this.accounts = [];
    this.favoriteIds = [];
    this.detailNestId = '';
    this.logsVisible = false;
    this.usersVisible = false;
    this.editAccountId = '';
    this.alertSettingsVisible = false;
    this.profileEditVisible = false;
    this.accountSecurityVisible = false;
    this.addNestVisible = false;
    this.toast('已退出登录');
    this.loginTimer = setTimeout(() => this.showLogin(), 260);
  }

  private ensureSignedIn(): boolean {
    if (this.repository.isSignedIn()) {
      this.signedIn = true;
      return true;
    }
    if (this.signedIn) {
      this.syncData();
      this.toast('登录已过期，请重新登录');
      this.showLogin();
      return false;
    }
    this.showLogin();
    this.toast('登录后查看机巢数据');
    return false;
  }

  private requirePermission(permission: Permission, label: string): boolean {
    if (!this.ensureSignedIn()) {
      return false;
    }
    if (!this.repository.hasPermission(permission)) {
      this.toast('无权访问' + label + '，当前角色权限不足');
      return false;
    }
    return true;
  }

  /* ---------------- 机巢 ---------------- */

  private openDetail(nestId: string): void {
    if (!this.ensureSignedIn()) {
      return;
    }
    this.detailNestId = nestId;
    this.commandResult = '';
    this.commandResultIsError = false;
    this.refreshFocusedNest();
  }

  private closeDetail(): void {
    this.detailNestId = '';
    this.commandResult = '';
    this.commandResultIsError = false;
  }

  private openAddNest(): void {
    if (!this.requirePermission(Permission.Config, '添加机巢')) {
      return;
    }
    this.addNestVisible = true;
  }

  /** 打开本地机巢数据编辑页（01 由开发板提供，不在编辑范围）。 */
  private openEditNestData(): void {
    if (!this.requirePermission(Permission.Config, '修改机巢数据')) {
      return;
    }
    this.editDataVisible = true;
  }

  private saveNestData(edit: LocalNestEdit): void {
    if (!this.requirePermission(Permission.Config, '修改机巢数据')) {
      return;
    }
    if (this.repository.updateLocalNestData(edit)) {
      this.syncData();
      this.toast('机巢数据已更新，告警已同步');
    }
  }

  private submitNest(name: string, deviceId: string, longitude: number, latitude: number): void {
    if (!this.requirePermission(Permission.Config, '添加机巢')) {
      this.addNestVisible = false;
      return;
    }
    this.repository.addNest(name, deviceId, longitude, latitude);
    this.addNestVisible = false;
    this.syncData();
    this.toast('机巢已添加，等待设备上线');
  }

  private runCommand(command: NestCommand): void {
    if (!this.requirePermission(Permission.Control, '远程控制')) {
      return;
    }
    const nest: Nest | null = this.repository.findNest(this.detailNestId);
    if (nest === null) {
      return;
    }
    if (command === NestCommand.EmergencyStop) {
      this.confirmEmergencyStop(command);
      return;
    }
    if (nest.mode === WorkMode.Auto) {
      this.getUIContext().showAlertDialog({
        title: '切换为手动模式',
        systemMaterial: AppMaterial.dialog(),
        transition: this.dialogTransition(),
        message: '当前为 AUTO 模式，手动下发指令将切换为 MANUAL，是否继续？',
        primaryButton: {
          value: '取消',
          action: () => {
          }
        },
        secondaryButton: {
          value: '确定',
          fontColor: this.scheme().accent,
          action: () => this.executeCommand(command)
        }
      });
      return;
    }
    this.executeCommand(command);
  }

  /**
   * 急停前二次确认：急停会立即中断机巢动作，必须显式确认。
   *
   * @param command 急停指令
   */
  private confirmEmergencyStop(command: NestCommand): void {
    this.getUIContext().showAlertDialog({
      title: '确认执行急停？',
      systemMaterial: AppMaterial.dialog(),
      transition: this.dialogTransition(),
      message: '急停会立即中断机巢当前动作，请确认现场安全后再执行。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '确认急停',
        fontColor: this.scheme().danger,
        action: () => this.executeCommand(command)
      }
    });
  }

  private executeCommand(command: NestCommand): void {
    const nestId: string = this.detailNestId;
    const requestId: string = 'CMD-' + Date.now().toString().slice(-6);
    this.publishCommandDownlink(command);
    this.commandResultIsError = false;
    this.commandResult = '指令下发中（请求 ID：' + requestId + '）…';
    this.issuedCommand = command + ':' + Date.now().toString();
    setTimeout(() => {
      const success: boolean = this.repository.executeCommand(nestId, command);
      if (!success) {
        if (this.detailNestId === nestId) {
          this.commandResult = '指令下发失败，请稍后重试';
          this.commandResultIsError = true;
        }
        return;
      }
      this.syncData();
      if (this.detailNestId === nestId) {
        this.commandResult = '执行成功 · 设备回执已收到';
      }
    }, 750);
  }

  /**
   * 把界面指令映射为固件指令名并通过 MQTT 下行。
   *
   * 未连接时只走本地演示，不影响界面；
   * 起飞/降落属于演示动作，固件未定义同名指令，因此不下发。
   *
   * @param command 指令
   */
  private publishCommandDownlink(command: NestCommand): void {
    let name: string = '';
    if (command === NestCommand.OpenLid) {
      name = 'open_door';
    } else if (command === NestCommand.CloseLid) {
      name = 'close_door';
    } else if (command === NestCommand.StartCharging) {
      name = 'start_charge';
    } else if (command === NestCommand.StopCharging) {
      name = 'stop_charge';
    } else if (command === NestCommand.EmergencyStop) {
      name = 'emergency_stop';
    }
    if (name.length === 0 || this.link.getState() !== MqttState.Connected) {
      return;
    }
    // 固件在 AUTO 模式下不接受手动动作（方案 BR-03），先切 MANUAL 再发指令
    const nest: Nest | null = this.repository.findNest(this.detailNestId);
    if (nest !== null && nest.mode === WorkMode.Auto) {
      this.link.publishCommand('set_mode', 'manual');
      setTimeout(() => {
        this.link.publishCommand(name);
      }, 350);
      return;
    }
    this.link.publishCommand(name);
  }

  private deleteNests(nestIds: string[]): void {
    if (!this.requirePermission(Permission.Config, '多选删除')) {
      return;
    }
    const removed: number = this.repository.deleteNests(nestIds);
    if (removed > 0) {
      this.syncData();
      this.toast('已删除 ' + removed.toString() + ' 个机巢');
    }
  }

  private openSelfCheck(): void {
    if (!this.requirePermission(Permission.Control, '一键自检')) {
      return;
    }
    this.selfCheckVisible = true;
  }

  /** 打开独立告警记录页，可带概览卡片的筛选范围。 */
  private openAlertRecords(scope: AlertScope): void {
    if (!this.ensureSignedIn()) {
      return;
    }
    this.alertScope = scope;
    this.alertRecordsVisible = true;
  }

  /** 打开告警时间轴页。 */
  private openTimeline(): void {
    if (!this.ensureSignedIn()) {
      return;
    }
    this.timelineVisible = true;
  }

  private openAlertSettings(): void {
    if (!this.requirePermission(Permission.Config, '告警设置')) {
      return;
    }
    this.alertSettingsVisible = true;
  }

  private openProfileEdit(): void {
    if (!this.ensureSignedIn()) {
      return;
    }
    this.profileEditVisible = true;
  }

  private openAccountSecurity(): void {
    if (!this.ensureSignedIn()) {
      return;
    }
    this.accountSecurityVisible = true;
  }

  private saveProfile(displayName: string, avatarUri: string): void {
    if (this.repository.updateProfile(displayName, avatarUri)) {
      this.syncData();
      this.profileEditVisible = false;
      this.toast('个人资料已更新');
    }
  }

  private handlePasswordChanged(): void {
    this.accountSecurityVisible = false;
    this.signOut();
    this.toast('密码已修改，请使用新密码重新登录');
  }

  private refresh(): void {
    this.syncData();
    this.toast('数据已同步');
  }

  /* ---------------- 告警 ---------------- */

  private markAllRead(): void {
    if (!this.requirePermission(Permission.Control, '告警处置')) {
      return;
    }
    const count: number = this.repository.markAllAlertsRead();
    this.syncData();
    this.toast(count > 0 ? '已全部标记为已读' : '没有未读告警');
  }

  private markAlertRead(alertId: string): void {
    if (!this.requirePermission(Permission.Control, '告警处置')) {
      return;
    }
    if (this.repository.markAlertRead(alertId)) {
      this.syncData();
    }
  }

  private resolveAlert(alertId: string): void {
    if (!this.requirePermission(Permission.Control, '告警处置')) {
      return;
    }
    if (this.repository.markAlertHandled(alertId)) {
      this.syncData();
    }
  }

  private deleteAlerts(alertIds: string[]): void {
    if (!this.requirePermission(Permission.Config, '多选删除')) {
      return;
    }
    const removed: number = this.repository.deleteAlerts(alertIds);
    if (removed > 0) {
      this.syncData();
      this.toast('已删除 ' + removed.toString() + ' 条告警');
    }
  }

  /* ---------------- 日志 / 用户 ---------------- */

  private openLogs(): void {
    if (!this.requirePermission(Permission.Audit, '后台日志')) {
      return;
    }
    this.logs = this.repository.listLogs();
    this.logsVisible = true;
  }

  private clearLogs(): void {
    this.getUIContext().showAlertDialog({
      title: '清空日志',
      systemMaterial: AppMaterial.dialog(),
      transition: this.dialogTransition(),
      message: '确定清空全部日志记录吗？',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '清空',
        fontColor: this.scheme().danger,
        action: () => {
          this.repository.clearLogs();
          this.logs = this.repository.listLogs();
          this.toast('日志已清空');
        }
      }
    });
  }

  private openUsers(): void {
    if (!this.requirePermission(Permission.ManageUsers, '用户管理')) {
      return;
    }
    this.accounts = this.repository.listAccounts();
    this.usersVisible = true;
  }

  private saveAccount(username: string, password: string): AuthResult {
    const result: AuthResult = this.repository.updateAccount(this.editAccountId, username, password);
    if (!result.isSuccess()) {
      return result;
    }
    this.syncData();
    this.editAccountId = '';
    this.toast('账号信息已保存');
    return result;
  }

  /* ---------------- 偏好设置 ---------------- */

  private setDarkMode(dark: boolean): void {
    // 跟随系统时，系统日夜切换会改变开关的 isOn 并回调 onChange；
    // 与当前主题一致的“设置”说明不是用户操作，直接忽略，避免误关跟随系统。
    if (dark === (this.themeMode === ThemeMode.Dark)) {
      return;
    }
    const mode: ThemeMode = dark ? ThemeMode.Dark : ThemeMode.Light;
    this.repository.setThemeMode(mode, true);
    this.followSystemTheme = false;
    this.themeMode = mode;
    this.applyWindowTheme(dark);
  }

  private setFollowSystemTheme(enabled: boolean): void {
    this.repository.setFollowSystemTheme(enabled);
    this.followSystemTheme = enabled;
    if (!enabled) {
      // 关闭跟随后仍保持当前主题，同时把系统组件切回该主题的深浅色
      this.applyWindowTheme(this.themeMode === ThemeMode.Dark);
      return;
    }
    const mode: ThemeMode = this.systemThemeMode();
    this.repository.setThemeMode(mode, false);
    this.themeMode = mode;
    this.applyWindowTheme(mode === ThemeMode.Dark);
  }

  private systemThemeMode(): ThemeMode {
    try {
      const context = this.getUIContext().getHostContext();
      if (context !== undefined) {
        const colorMode: ConfigurationConstant.ColorMode | undefined =
          (context as common.UIAbilityContext).config.colorMode;
        if (colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK) {
          return ThemeMode.Dark;
        }
        if (colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT) {
          return ThemeMode.Light;
        }
      }
    } catch (error) {
      Logger.error('Failed to read system color mode', error);
    }
    return themeModeOf(this.themeMode);
  }

  private applyWindowTheme(dark: boolean): void {
    WindowChrome.getInstance().updateTheme(dark, this.scheme().pageBackground);
    this.applyAppColorMode(dark);
    this.applyStartWindowBackground();
  }

  /**
   * 把当前主题的页面底色同步给系统启动页。
   *
   * 系统启动页只能跟随系统深浅色，读不到应用内主题；启动后写回窗口管理器，
   * 下次冷启动即可使用与应用当前主题一致的启动页底色。
   */
  private applyStartWindowBackground(): void {
    try {
      const background: string = this.scheme().pageBackground;
      if (background.length !== 7 || background.charAt(0) !== '#') {
        return;
      }
      const value: number = Number.parseInt(background.substring(1), 16);
      window.setStartWindowBackgroundColor('entry', 'EntryAbility', ColorMetrics.numeric(value))
        .catch((error: Object) => {
          Logger.warn('Failed to set start window background: ' + JSON.stringify(error));
        });
    } catch (error) {
      Logger.warn('Failed to set start window background');
    }
  }

  /**
   * 系统对话框开合动画：轻微缩放 + 淡入淡出。
   *
   * @returns 过渡效果
   */
  private dialogTransition(): TransitionEffect {
    return TransitionEffect.scale({ x: 0.92, y: 0.92 })
      .combine(TransitionEffect.OPACITY)
      .animation({ duration: 220, curve: Curve.Friction });
  }

  /**
   * 同步应用级深浅色。
   *
   * HDS 页签栏等系统组件按应用配置取深浅色资源，应用内手动切换主题时必须同步，
   * 否则深色页面下悬浮底栏仍会使用浅色材质。
   *
   * @param dark 是否深色
   */
  private applyAppColorMode(dark: boolean): void {
    try {
      const context = this.getUIContext().getHostContext();
      if (context === undefined) {
        return;
      }
      const followSystem: boolean = !this.repository.isThemeManuallySet();
      const mode: ConfigurationConstant.ColorMode = followSystem ?
        ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET :
        (dark ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK :
          ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
      (context as common.UIAbilityContext).getApplicationContext().setColorMode(mode);
    } catch (error) {
      Logger.error('Failed to apply application color mode', error);
    }
  }

  private setNotifications(enabled: boolean): void {
    this.repository.setNotificationEnabled(enabled);
    this.notificationsEnabled = enabled;
  }

  private showAbout(): void {
    this.getUIContext().showAlertDialog({
      title: '关于系统',
      systemMaterial: AppMaterial.dialog(),
      transition: this.dialogTransition(),
      message: '无人机机巢管控系统\n版本：' + AppConstants.APP_VERSION + '\n技术栈：ArkTS / ArkUI · HarmonyOS',
      confirm: {
        value: '知道了',
        action: () => {
        }
      }
    });
  }

  /* ---------------- 设备接入 ---------------- */

  /** 启动时按已保存配置自动连接开发板。 */
  private startLink(): void {
    this.linkConfig = this.repository.getLinkConfig();
    this.link.onState = (state: MqttState, detail: string) => this.applyLinkState(state, detail);
    this.link.onTraffic = (direction: string, topic: string, payload: string) => {
      this.pushMqttLog(direction, topic, payload, LogKind.MqttMessage);
    };
    this.link.onTelemetry = (snapshot: TelemetrySnapshot) => this.applyTelemetry(snapshot);
    this.link.onEvent = (event: DeviceEvent) => this.applyDeviceEvent(event);
    if (!this.linkConfig.isUsable()) {
      this.applyLinkState(MqttState.Idle, '未配置');
      return;
    }
    if (!this.linkConfig.autoConnect) {
      this.applyLinkState(MqttState.Idle, '已配置（未自动连接）');
      return;
    }
    this.link.connect(this.linkConfig);
  }

  private applyLinkState(state: MqttState, detail: string): void {
    const wasConnected: boolean = this.linkConnected;
    this.linkConnected = state === MqttState.Connected;
    this.repository.setLinkedNestConnected(this.linkConnected);
    this.syncData();
    if (state === MqttState.Connected) {
      this.linkText = 'MQTT 已连接';
      this.linkError = '';
      this.pushMqttLog('连接', this.linkConfig.host + ':' + this.linkConfig.port.toString(),
        '设备 ' + this.linkConfig.deviceId, LogKind.MqttConnected);
      return;
    }
    if (state === MqttState.Connecting) {
      this.linkText = 'MQTT 连接中…';
      return;
    }
    if (state === MqttState.Failed) {
      this.linkText = 'MQTT 连接失败';
      this.linkError = detail;
      this.pushMqttLog('失败', this.linkConfig.host + ':' + this.linkConfig.port.toString(),
        detail, LogKind.MqttDisconnected);
      return;
    }
    if (state === MqttState.Disconnected) {
      this.linkText = 'MQTT 已断开';
      this.linkError = detail;
      this.pushMqttLog('断开', this.linkConfig.host + ':' + this.linkConfig.port.toString(),
        detail, LogKind.MqttDisconnected);
      return;
    }
    if (wasConnected) {
      this.pushMqttLog('断开', this.linkConfig.host + ':' + this.linkConfig.port.toString(),
        '主动断开连接', LogKind.MqttDisconnected);
    }
    this.linkText = detail.length > 0 ? 'MQTT ' + detail : 'MQTT 未连接';
  }

  /**
   * 追加一条 MQTT 实时日志，并同步写入后台日志。
   *
   * @param tag 连接 / 接收 / 发送 / 断开 / 失败
   * @param topic 主题或地址
   * @param detail 摘要
   * @param kind 需要持久化时的日志类型
   */
  private pushMqttLog(tag: string, topic: string, detail: string, kind?: LogKind): void {
    const entry: MqttLogEntry = new MqttLogEntry();
    entry.time = Date.now();
    entry.tag = tag;
    entry.topic = topic;
    entry.detail = detail.length > 160 ? detail.substring(0, 160) + '…' : detail;
    this.mqttLogs = [entry].concat(this.mqttLogs).slice(0, 50);
    if (kind !== undefined) {
      this.repository.recordMqttLog(kind, topic, tag + ' · ' + entry.detail, detail);
    }
  }

  /** 属性上报：写入仓库并按 1 秒节流刷新界面。 */
  private applyTelemetry(snapshot: TelemetrySnapshot): void {
    if (!this.linkConnected) {
      // 链路未连接时不接收数据，离线设备的数据保持最后一次上报
      return;
    }
    // 设备实际 ID 与配置不一致时，以设备为准修正，保证指令发到正确的主题
    if (snapshot.deviceId.length > 0 && snapshot.deviceId !== this.linkConfig.deviceId) {
      this.link.adoptDeviceId(snapshot.deviceId);
      this.linkConfig.deviceId = snapshot.deviceId;
      this.repository.saveLinkConfig(this.linkConfig);
    }
    const nestId: string = this.repository.applyTelemetry(snapshot);
    if (nestId.length === 0) {
      return;
    }
    const now: number = Date.now();
    if (now - this.lastTelemetrySync < 900) {
      return;
    }
    this.lastTelemetrySync = now;
    this.syncData();
  }

  /** 事件上报：写入告警并提示。 */
  private applyDeviceEvent(event: DeviceEvent): void {
    const alert: AlertRecord | null = this.repository.ingestDeviceEvent(event);
    if (alert === null) {
      return;
    }
    this.syncData();
    this.toast('设备告警：' + alertTypeText(alert.type));
  }

  private openLinkSettings(): void {
    this.linkConfig = this.repository.getLinkConfig();
    this.linkVisible = true;
  }

  /** 扫码：识别设备编号/接入配置并打开设备接入页。 */
  private startScan(): void {
    scanBarcode.startScanForResult(getContext(this)).then((result) => {
      const value: string = result.originalValue;
      if (value.length === 0) {
        this.toast('未识别到有效内容');
        return;
      }
      this.toast('扫码结果：' + value);
      if (value.indexOf('DN-') >= 0 || value.indexOf('mqtt') >= 0 || value.indexOf('device') >= 0) {
        this.openLinkSettings();
      }
    }).catch((error: BusinessError) => {
      this.toast('扫码未完成：' + error.message);
    });
  }

  private connectWithConfig(config: LinkConfig): void {
    this.repository.saveLinkConfig(config);
    this.linkConfig = config;
    this.linkVisible = false;
    const linked: boolean = this.repository.ensureLinkedNest(config.deviceId) !== null;
    this.syncData();
    if (!linked) {
      this.toast('设备 ID 为空，未建立机巢记录');
      return;
    }
    this.toast('正在连接 ' + config.host + ':' + config.port.toString());
    this.link.connect(config);
  }

  private disconnectLink(): void {
    this.link.disconnect();
    this.applyLinkState(MqttState.Idle, '已手动断开');
    this.toast('已断开设备连接');
  }

  private openSensors(): void {
    this.sensorsVisible = true;
  }

  /** 打开环境趋势页。 */
  private openEnvTrend(): void {
    this.envTrendVisible = true;
  }

  /** 打开「了解更多」警方提示海报。 */
  private openNotice(): void {
    this.noticeVisible = true;
  }

  /** 打开按状态筛选的设备列表。 */
  private openNestList(filter: HomeFilter): void {
    this.nestListFilter = filter;
    this.nestListPickMode = false;
    this.nestListVisible = true;
  }

  /** 打开设备列表并进入「点击添加常用」模式。 */
  private openFavoriteList(): void {
    this.nestListFilter = HomeFilter.All;
    this.nestListPickMode = true;
    this.nestListVisible = true;
  }

  /** 切换常用机巢（设备列表长按）。 */
  private toggleFavorite(nestId: string): void {
    const wasFavorite: boolean = this.favoriteIds.includes(nestId);
    this.repository.toggleFavoriteNest(nestId);
    this.favoriteIds = this.repository.listFavoriteNestIds();
    this.toast(wasFavorite ? '已移出常用机巢' : '已加入常用机巢');
  }

  /** 自测：向设备主题发一条模拟上报，验证解析与界面刷新链路。 */
  private sendTestTelemetry(): void {
    const sent: boolean = this.link.publishSampleTelemetry();
    this.toast(sent ? '已发送测试上报，请查看传感器详情' : '尚未连接，无法发送');
  }

  /* ---------------- 提示 ---------------- */

  private toast(message: string): void {
    this.toastMessage = message;
    if (this.toastTimer !== -1) {
      clearTimeout(this.toastTimer);
    }
    this.toastTimer = setTimeout(() => {
      this.toastMessage = '';
      this.toastTimer = -1;
    }, 2400);
  }

  @Builder
  mainShell() {
    MainShell({
      signedIn: this.signedIn,
      homeRequest: this.homeRequest,
      onTabChange: (tab: number) => {
        this.currentTab = tab;
      },
      username: this.username,
      displayName: this.displayName,
      role: this.role,
      nests: this.nests,
      alerts: this.alerts,
      notificationsEnabled: this.notificationsEnabled,
      followSystemTheme: this.followSystemTheme,
      lastSyncAt: this.lastSyncAt,
      onSignIn: () => this.showLogin(),
      onAddNest: () => this.openAddNest(),
      onOpenDetail: (nestId: string) => this.openDetail(nestId),
      onOpenAlertRecords: (scope: AlertScope) => this.openAlertRecords(scope),
      onOpenTimeline: () => this.openTimeline(),
      avatarUri: this.avatarUri,
      onOpenAlertSettings: () => this.openAlertSettings(),
      onOpenProfileEdit: () => this.openProfileEdit(),
      onOpenAccountSecurity: () => this.openAccountSecurity(),
      onMarkAllRead: () => this.markAllRead(),
      onOpenLogs: () => this.openLogs(),
      onOpenUsers: () => this.openUsers(),
      onSignOut: () => this.confirmSignOut(),
      onNotificationsChange: (enabled: boolean) => this.setNotifications(enabled),
      onThemeChange: (dark: boolean) => this.setDarkMode(dark),
      onFollowSystemChange: (enabled: boolean) => this.setFollowSystemTheme(enabled),
      onAbout: () => this.showAbout(),
      onToast: (message: string) => this.toast(message),
      linkText: this.linkText,
      onOpenLink: () => this.openLinkSettings(),
      onEditNestData: () => this.openEditNestData(),
      onScan: () => this.startScan(),
      onSelfCheck: () => this.openSelfCheck(),
      onRefresh: () => this.refresh(),
      onOpenEnvTrend: () => this.openEnvTrend(),
      onOpenNotice: () => this.openNotice(),
      onOpenNestList: (filter: HomeFilter) => this.openNestList(filter),
      onOpenFavoriteList: () => this.openFavoriteList(),
      favoriteIds: this.favoriteIds,
      onDeleteNests: (nestIds: string[]) => this.deleteNests(nestIds),
      onDeleteAlerts: (alertIds: string[]) => this.deleteAlerts(alertIds)
    })
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 登录前后使用不同分支，强制重建 MainShell，避免复用未登录态实例导致页签布局错位
      if (this.signedIn) {
        Column() {
          this.mainShell()
        }
        .width('100%')
        .height('100%')
      } else {
        Column() {
          this.mainShell()
        }
        .width('100%')
        .height('100%')
      }

      if (this.loginVisible) {
        Stack({ alignContent: this.wide ? Alignment.Center : Alignment.Bottom }) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor(this.scheme().scrim)
            .onClick(() => this.hideLogin())
            .transition(TransitionEffect.OPACITY.animation({ duration: 200 }))

          LoginSheet({
            centered: this.wide,
            onLogin: (username: string, password: string, remember: boolean) =>
            this.handleLogin(username, password, remember),
            onRegister: (username: string, password: string) => this.handleRegister(username, password),
            onClose: () => this.hideLogin()
          })
            .transition(this.wide ?
              TransitionEffect.scale({ x: 0.96, y: 0.96 })
                .combine(TransitionEffect.OPACITY)
                .animation({ duration: 220, curve: Curve.EaseOut }) :
              TransitionEffect.translate({ y: '100%' }).animation({ duration: 280, curve: Curve.EaseOut }))
        }
        .width('100%')
        .height('100%')
      }

      if (this.nestListVisible) {
        NestListPage({
          nests: this.nests,
          initialFilter: this.nestListFilter,
          pickMode: this.nestListPickMode,
          favoriteIds: this.favoriteIds,
          onToggleFavorite: (nestId: string) => this.toggleFavorite(nestId),
          onSelfCheck: () => this.openSelfCheck(),
          onRefresh: () => this.refresh(),
          onAddNest: () => this.openAddNest(),
          onDeleteNests: (nestIds: string[]) => this.deleteNests(nestIds),
          onBack: () => {
            this.nestListVisible = false;
            this.requestHome();
          },
          onOpen: (nestId: string) => this.openDetail(nestId)
        })
          .transition(TransitionEffect.translate({ x: '100%' }).animation({ duration: 260, curve: Curve.EaseOut }))
      }

      if (this.addNestVisible) {
        AddNestSheet({
          onCancel: () => {
            this.addNestVisible = false;
          },
          onSubmit: (name: string, deviceId: string, longitude: number, latitude: number) =>
          this.submitNest(name, deviceId, longitude, latitude)
        })
          .transition(TransitionEffect.translate({ y: '100%' }).animation({ duration: 260, curve: Curve.EaseOut }))
      }

      if (this.editDataVisible) {
        EditNestDataPage({
          nests: this.nests,
          onBack: () => {
            this.editDataVisible = false;
          },
          onSave: (edit: LocalNestEdit) => this.saveNestData(edit)
        })
          .transition(TransitionEffect.translate({ x: '100%' }).animation({ duration: 260, curve: Curve.EaseOut }))
      }

      if (this.alertRecordsVisible) {
        AlertRecordsPage({
          alerts: this.alerts,
          nests: this.nests,
          initialScope: this.alertScope,
          canManage: this.role === UserRole.Admin,
          onBack: () => {
            this.alertRecordsVisible = false;
            this.requestHome();
          },
          onRead: (alertId: string) => this.markAlertRead(alertId),
          onResolve: (alertId: string) => this.resolveAlert(alertId),
          onMarkAllRead: () => this.markAllRead(),
          onDeleteAlerts: (alertIds: string[]) => this.deleteAlerts(alertIds),
          onToast: (message: string) => this.toast(message),
          onOpenNest: (nestId: string) => this.openDetail(nestId)
        })
          .transition(TransitionEffect.translate({ x: '100%' }).animation({ duration: 260, curve: Curve.EaseOut }))
      }

      if (this.timelineVisible) {
        AlertTimelinePage({
          alerts: this.alerts,
          nests: this.nests,
          onBack: () => {
            this.timelineVisible = false;
            this.requestHome();
          },
          onOpenNest: (nestId: string) => this.openDetail(nestId)
        })
          .transition(TransitionEffect.translate({ x: '100%' }).animation({ duration: 260, curve: Curve.EaseOut }))
      }

      if (this.alertSettingsVisible) {
        AlertSettingsPage({
          onBack: () => {
            this.alertSettingsVisible = false;
          },
          onSaved: () => this.syncData(),
          onToast: (message: string) => this.toast(message)
        })
          .transition(TransitionEffect.translate({ x: '100%' }).animation({ duration: 260, curve: Curve.EaseOut }))
      }

      if (this.profileEditVisible) {
        ProfileEditPage({
          displayName: this.displayName.length > 0 ? this.displayName : this.username,
          avatarUri: this.avatarUri,
          onBack: () => {
            this.profileEditVisible = false;
          },
          onSave: (name: string, avatar: string) => this.saveProfile(name, avatar),
          onToast: (message: string) => this.toast(message)
        })
          .transition(TransitionEffect.translate({ x: '100%' }).animation({ duration: 260, curve: Curve.EaseOut }))
      }

      if (this.accountSecurityVisible) {
        AccountSecurityPage({
          onBack: () => {
            this.accountSecurityVisible = false;
          },
          onPasswordChanged: () => this.handlePasswordChanged(),
          onToast: (message: string) => this.toast(message)
        })
          .transition(TransitionEffect.translate({ x: '100%' }).animation({ duration: 260, curve: Curve.EaseOut }))
      }

      if (this.detailNestId.length > 0) {
        NestDetailPage({
          nest: this.focusedNest,
          resultText: this.commandResult,
          resultError: this.commandResultIsError,
          issued: this.issuedCommand,
          onClose: () => {
            this.closeDetail();
          },
          onCommand: (command: NestCommand) => this.runCommand(command),
          onOpenSensors: () => this.openSensors()
        })
          .transition(TransitionEffect.translate({ x: '100%' }).animation({ duration: 260, curve: Curve.EaseOut }))
      }

      if (this.sensorsVisible) {
        SensorDetailPage({
          nestId: this.focusedNest.id,
          linkText: this.linkText,
          onBack: () => {
            this.sensorsVisible = false;
          },
          onRefresh: () => {
            this.syncData();
            this.toast('数据已同步');
          }
        })
          .transition(TransitionEffect.translate({ x: '100%' }).animation({ duration: 260, curve: Curve.EaseOut }))
      }

      if (this.envTrendVisible) {
        EnvTrendPage({
          nests: this.nests,
          onBack: () => {
            this.envTrendVisible = false;
            this.requestHome();
          }
        })
          .transition(TransitionEffect.translate({ x: '100%' }).animation({ duration: 260, curve: Curve.EaseOut }))
      }

      if (this.linkVisible) {
        LinkSettingsPage({
          config: this.linkConfig,
          stateText: this.linkText + (this.linkError.length > 0 ? ' · ' + this.linkError : ''),
          lastError: this.linkError,
          mqttLogs: this.mqttLogs,
          onBack: () => {
            this.linkVisible = false;
          },
          onConnect: (config: LinkConfig) => this.connectWithConfig(config),
          onDisconnect: () => this.disconnectLink(),
          onTest: () => this.sendTestTelemetry()
        })
          .transition(TransitionEffect.translate({ x: '100%' }).animation({ duration: 260, curve: Curve.EaseOut }))
      }

      if (this.logsVisible) {
        LogsPage({
          logs: this.logs,
          onBack: () => {
            this.logsVisible = false;
          },
          onClear: () => this.clearLogs()
        })
      }

      if (this.usersVisible) {
        UsersPage({
          users: this.accounts,
          currentUsername: this.username,
          onBack: () => {
            this.usersVisible = false;
          },
          onEdit: (accountId: string) => {
            this.editAccountId = accountId;
          },
          onRoleChanged: () => {
            this.accounts = this.repository.listAccounts();
          },
          onToast: (message: string) => this.toast(message)
        })
      }

      if (this.editAccountId.length > 0) {
        EditAccountDialog({
          accountId: this.editAccountId,
          accounts: this.accounts,
          onCancel: () => {
            this.editAccountId = '';
          },
          onSave: (username: string, password: string) => this.saveAccount(username, password)
        })
          .transition(TransitionEffect.scale({ x: 0.94, y: 0.94 })
            .combine(TransitionEffect.OPACITY)
            .animation({ duration: 220, curve: Curve.EaseOut }))
      }

      if (this.noticeVisible) {
        NoticePage({
          onClose: () => {
            this.noticeVisible = false;
          }
        })
          .transition(TransitionEffect.OPACITY.animation({ duration: 180 }))
      }

      if (this.selfCheckVisible) {
        SelfCheckDialog({
          onClose: () => {
            this.selfCheckVisible = false;
          },
          onFinished: () => this.syncData(),
          onView: () => {
            this.selfCheckVisible = false;
            this.openAlertRecords(AlertScope.All);
          }
        })
          .transition(TransitionEffect.scale({ x: 0.94, y: 0.94 })
            .combine(TransitionEffect.OPACITY)
            .animation({ duration: 200, curve: Curve.EaseOut }))
      }

      if (this.toastMessage.length > 0) {
        Stack({ alignContent: Alignment.Bottom }) {
          AppToast({
            message: this.toastMessage,
            bottomOffset: this.detailNestId.length > 0 ? 48 : 108
          })
        }
        .width('100%')
        .height('100%')
        .hitTestBehavior(HitTestMode.None)
        .transition(TransitionEffect.translate({ y: 16 })
          .combine(TransitionEffect.OPACITY)
          .animation({ duration: 200, curve: Curve.EaseOut }))
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.scheme().pageBackground)
    .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT],
      [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END])
  }
}

