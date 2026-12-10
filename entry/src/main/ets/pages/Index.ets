import { BusinessError, emitter } from '@kit.BasicServicesKit';
import { scanBarcode } from '@kit.ScanKit';
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { KeyboardAvoidMode } from '@kit.ArkUI';
import { AuthResult } from '../model/Auth';
import { AlertRecord } from '../model/Alert';
import { AuditLog } from '../model/AuditLog';
import { NestCommand } from '../model/Command';
import { Nest, WorkMode } from '../model/Nest';
import { Account, Permission, Session, UserRole } from '../model/User';
import { AppConstants } from '../common/AppConstants';
import { AppMaterial } from '../common/AppMaterial';
import { alertTypeText } from '../common/Formatters';
import { Logger } from '../common/Logger';
import { WindowChrome } from '../common/WindowChrome';
import { AppRepository } from '../data/AppRepository';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';
import { AppToast } from '../components/AppToast';
import { MainShell } from '../views/shell/MainShell';
import { LoginSheet } from '../views/auth/LoginSheet';
import { AddNestSheet } from '../views/dialogs/AddNestSheet';
import { EditAccountDialog } from '../views/dialogs/EditAccountDialog';
import { NestDetailPage } from '../views/detail/NestDetailPage';
import { SensorDetailPage } from '../views/detail/SensorDetailPage';
import { LinkSettingsPage } from '../views/link/LinkSettingsPage';
import { DeviceEvent, DeviceLink, LinkConfig, TelemetrySnapshot } from '../link/DeviceLink';
import { MqttState } from '../link/MqttClient';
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

  @State private signedIn: boolean = false;
  @State private username: string = '';
  @State private displayName: string = '';
  @State private role: UserRole = UserRole.User;
  @State private nests: Nest[] = [];
  @State private alerts: AlertRecord[] = [];
  @State private logs: AuditLog[] = [];
  @State private accounts: Account[] = [];
  @State private notificationsEnabled: boolean = true;
  @State private followSystemTheme: boolean = true;

  @State @Watch('onOverlayVisibilityChanged') private loginVisible: boolean = false;
  @State @Watch('onOverlayVisibilityChanged') private addNestVisible: boolean = false;
  @State private detailNestId: string = '';
  @State private logsVisible: boolean = false;
  @State private usersVisible: boolean = false;
  @State @Watch('onOverlayVisibilityChanged') private editAccountId: string = '';
  @State private commandResult: string = '';
  @State private commandResultIsError: boolean = false;
  /** 已受理并下发的指令令牌（指令 + 时间戳），供三维视图同步动画。 */
  @State private issuedCommand: string = '';
  @State private toastMessage: string = '';
  /** 设备接入状态与配置。 */
  @State private linkText: string = 'MQTT 未连接';
  @State private linkError: string = '';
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

  aboutToAppear(): void {
    this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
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
    if (this.linkVisible) {
      this.linkVisible = false;
      return true;
    }
    if (this.sensorsVisible) {
      this.sensorsVisible = false;
      return true;
    }
    if (this.loginVisible) {
      this.hideLogin();
      return true;
    }
    if (this.addNestVisible) {
      this.addNestVisible = false;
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
    if (this.logsVisible) {
      this.logsVisible = false;
      return true;
    }
    if (this.usersVisible) {
      this.usersVisible = false;
      return true;
    }
    return false;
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
  private onOverlayVisibilityChanged(): void {
    const dimmed: boolean = this.loginVisible || this.addNestVisible || this.editAccountId.length > 0;
    WindowChrome.getInstance().setDimmed(dimmed);
  }

  private onSystemThemeChanged(): void {
    this.themeMode = this.repository.getThemeMode();
    this.applyWindowTheme(this.themeMode === ThemeMode.Dark);
  }

  /* ---------------- 数据同步 ---------------- */

  private syncData(): void {
    this.nests = this.repository.listNests();
    this.alerts = this.repository.listAlerts();
    this.logs = this.repository.listLogs();
    this.accounts = this.repository.listAccounts();
    this.notificationsEnabled = this.repository.isNotificationEnabled();
    this.followSystemTheme = !this.repository.isThemeManuallySet();
    const session: Session | null = this.repository.currentSession();
    this.signedIn = session !== null;
    if (session !== null) {
      this.username = session.username;
      this.displayName = session.displayName;
      this.role = session.role;
    } else {
      this.username = '';
      this.displayName = '';
      this.role = UserRole.User;
    }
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
    this.role = UserRole.User;
    this.nests = [];
    this.alerts = [];
    this.logs = [];
    this.accounts = [];
    this.detailNestId = '';
    this.logsVisible = false;
    this.usersVisible = false;
    this.editAccountId = '';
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
      this.toast('无权访问' + label + '，该功能仅管理员可用');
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

  private selfCheck(): void {
    if (!this.ensureSignedIn()) {
      return;
    }
    const result = this.repository.runSelfCheck();
    this.syncData();
    this.toast('自检完成：' + result.deviceCount.toString() + ' 台设备，' + result.alarmCount.toString() + ' 台告警');
  }

  private refresh(): void {
    this.syncData();
    this.toast('数据已同步');
  }

  /* ---------------- 告警 ---------------- */

  private markAllRead(): void {
    if (!this.ensureSignedIn()) {
      return;
    }
    const count: number = this.repository.markAllAlertsRead();
    this.syncData();
    this.toast(count > 0 ? '已全部标记为已读' : '没有未读告警');
  }

  private markAlertRead(alertId: string): void {
    if (!this.ensureSignedIn()) {
      return;
    }
    if (this.repository.markAlertRead(alertId)) {
      this.syncData();
    }
  }

  private resolveAlert(alertId: string): void {
    if (!this.ensureSignedIn()) {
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
      message: '无人机机巢管控系统\n版本：v2.2.0\n技术栈：ArkTS / ArkUI · HarmonyOS',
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
    this.link.onTelemetry = (snapshot: TelemetrySnapshot) => this.applyTelemetry(snapshot);
    this.link.onEvent = (event: DeviceEvent) => this.applyDeviceEvent(event);
    if (!this.linkConfig.isUsable()) {
      this.applyLinkState(MqttState.Idle, '未配置');
      return;
    }
    // 配置了设备 ID 就先确保列表里有对应机巢，避免遥测落到别的演示设备上
    if (this.repository.ensureLinkedNest(this.linkConfig.deviceId) !== null) {
      this.syncData();
    }
    if (!this.linkConfig.autoConnect) {
      this.applyLinkState(MqttState.Idle, '已配置（未自动连接）');
      return;
    }
    this.link.connect(this.linkConfig);
  }

  private applyLinkState(state: MqttState, detail: string): void {
    if (state === MqttState.Connected) {
      this.linkText = 'MQTT 已连接';
      this.linkError = '';
      return;
    }
    if (state === MqttState.Connecting) {
      this.linkText = 'MQTT 连接中…';
      return;
    }
    if (state === MqttState.Failed) {
      this.linkText = 'MQTT 连接失败';
      this.linkError = detail;
      return;
    }
    if (state === MqttState.Disconnected) {
      this.linkText = 'MQTT 已断开';
      this.linkError = detail;
      return;
    }
    this.linkText = detail.length > 0 ? 'MQTT ' + detail : 'MQTT 未连接';
  }

  /** 属性上报：写入仓库并按 1 秒节流刷新界面。 */
  private applyTelemetry(snapshot: TelemetrySnapshot): void {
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
      username: this.username,
      displayName: this.displayName,
      role: this.role,
      nests: this.nests,
      alerts: this.alerts,
      notificationsEnabled: this.notificationsEnabled,
      followSystemTheme: this.followSystemTheme,
      onSignIn: () => this.showLogin(),
      onAddNest: () => this.openAddNest(),
      onOpenDetail: (nestId: string) => this.openDetail(nestId),
      onReadAlert: (alertId: string) => this.markAlertRead(alertId),
      onResolveAlert: (alertId: string) => this.resolveAlert(alertId),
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
      onScan: () => this.startScan(),
      onSelfCheck: () => this.selfCheck(),
      onRefresh: () => this.refresh(),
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
        Stack({ alignContent: Alignment.Bottom }) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor(this.scheme().scrim)
            .onClick(() => this.hideLogin())
            .transition(TransitionEffect.OPACITY.animation({ duration: 200 }))

          LoginSheet({
            onLogin: (username: string, password: string, remember: boolean) =>
            this.handleLogin(username, password, remember),
            onRegister: (username: string, password: string) => this.handleRegister(username, password),
            onClose: () => this.hideLogin()
          })
            .transition(TransitionEffect.translate({ y: '100%' }).animation({ duration: 280, curve: Curve.EaseOut }))
        }
        .width('100%')
        .height('100%')
      }

      if (this.addNestVisible) {
        AddNestSheet({
          onCancel: () => {
            this.addNestVisible = false;
          },
          onSubmit: (name: string, deviceId: string, longitude: number, latitude: number) =>
          this.submitNest(name, deviceId, longitude, latitude)
        })
      }

      if (this.detailNestId.length > 0) {
        NestDetailPage({
          nest: this.focusedNest,
          resultText: this.commandResult,
          resultError: this.commandResultIsError,
          issued: this.issuedCommand,
          onClose: () => this.closeDetail(),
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

      if (this.linkVisible) {
        LinkSettingsPage({
          config: this.linkConfig,
          stateText: this.linkText + (this.linkError.length > 0 ? ' · ' + this.linkError : ''),
          lastError: this.linkError,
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
          onBack: () => {
            this.usersVisible = false;
          },
          onEdit: (accountId: string) => {
            this.editAccountId = accountId;
          }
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
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.scheme().pageBackground)
    .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT],
      [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END])
  }
}

