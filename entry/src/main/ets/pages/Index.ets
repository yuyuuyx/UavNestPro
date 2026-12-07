import { emitter } from '@kit.BasicServicesKit';
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { KeyboardAvoidMode, window } from '@kit.ArkUI';
import { AuthResult } from '../model/Auth';
import { AlertRecord } from '../model/Alert';
import { AuditLog } from '../model/AuditLog';
import { NestCommand } from '../model/Command';
import { Nest, WorkMode } from '../model/Nest';
import { Account, Permission, Session, UserRole } from '../model/User';
import { AppConstants } from '../common/AppConstants';
import { Logger } from '../common/Logger';
import { WindowStyler } from '../common/WindowStyler';
import { AppStrings, Language, languageOf } from '../localization/AppStrings';
import { TextId } from '../localization/TextId';
import { AppRepository } from '../data/AppRepository';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';
import { AppToast } from '../components/AppToast';
import { MainShell } from '../views/shell/MainShell';
import { LoginSheet } from '../views/auth/LoginSheet';
import { AddNestSheet } from '../views/dialogs/AddNestSheet';
import { EditAccountDialog } from '../views/dialogs/EditAccountDialog';
import { NestDetailPage } from '../views/detail/NestDetailPage';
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
  @StorageLink('appLanguage') languageCode: string = Language.Chinese;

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

  @State private loginVisible: boolean = false;
  @State private addNestVisible: boolean = false;
  @State private detailNestId: string = '';
  @State private logsVisible: boolean = false;
  @State private usersVisible: boolean = false;
  @State private editAccountId: string = '';
  @State private commandResult: string = '';
  @State private commandResultIsError: boolean = false;
  @State private toastMessage: string = '';

  @State private safeTop: number = 0;
  @State private safeBottom: number = 0;

  private readonly repository: AppRepository = AppRepository.getInstance();
  private mainWindow: window.Window | null = null;
  private toastTimer: number = -1;
  private loginTimer: number = -1;

  aboutToAppear(): void {
    this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    this.themeMode = this.repository.getThemeMode();
    this.languageCode = this.repository.getLanguage();
    this.notificationsEnabled = this.repository.isNotificationEnabled();
    this.followSystemTheme = !this.repository.isThemeManuallySet();
    this.syncData();
    this.bindWindow();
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
    if (this.mainWindow !== null) {
      this.mainWindow.off('windowSizeChange');
      this.mainWindow.off('avoidAreaChange');
      this.mainWindow = null;
    }
  }

  onPageShow(): void {
    if (this.mainWindow === null) {
      this.bindWindow();
    }
    if (this.signedIn) {
      this.syncData();
    }
  }

  onBackPress(): boolean {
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

  private language(): Language {
    return languageOf(this.languageCode);
  }

  /* ---------------- 窗口与安全区 ---------------- */

  private bindWindow(): void {
    try {
      const context = this.getUIContext().getHostContext();
      if (context === undefined) {
        return;
      }
      window.getLastWindow(context).then((mainWindow: window.Window) => {
        this.mainWindow = mainWindow;
        WindowStyler.apply(mainWindow, this.themeMode === ThemeMode.Dark);
        this.updateInsets(mainWindow);
        mainWindow.on('windowSizeChange', () => this.updateInsets(mainWindow));
        mainWindow.on('avoidAreaChange', () => this.updateInsets(mainWindow));
      }).catch((error: Object) => Logger.error('Failed to obtain main window', error));
    } catch (error) {
      Logger.error('Failed to bind window', error);
    }
  }

  private updateInsets(mainWindow: window.Window): void {
    try {
      const systemArea: window.AvoidArea = mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      this.safeTop = this.getUIContext().px2vp(systemArea.topRect.height);
      let bottom: number = systemArea.bottomRect.height;
      try {
        const indicatorArea: window.AvoidArea =
          mainWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
        bottom = Math.max(bottom, indicatorArea.bottomRect.height);
      } catch (error) {
        Logger.error('Failed to read navigation indicator inset', error);
      }
      this.safeBottom = this.getUIContext().px2vp(bottom);
    } catch (error) {
      Logger.error('Failed to read window insets', error);
    }
  }

  private onSystemThemeChanged(): void {
    this.themeMode = this.repository.getThemeMode();
    if (this.mainWindow !== null) {
      const dark: boolean = this.themeMode === ThemeMode.Dark;
      WindowStyler.apply(this.mainWindow, dark);
      WindowStyler.setBackground(this.mainWindow, this.scheme().pageBackground);
    }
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
    this.toast(AppStrings.format(TextId.WelcomeBack, this.language(), name));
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
    this.toast(AppStrings.text(TextId.ToastSignedOut, this.language()));
    this.loginTimer = setTimeout(() => this.showLogin(), 260);
  }

  private ensureSignedIn(): boolean {
    if (this.repository.isSignedIn()) {
      this.signedIn = true;
      return true;
    }
    if (this.signedIn) {
      this.syncData();
      this.toast(AppStrings.text(TextId.SessionExpired, this.language()));
      this.showLogin();
      return false;
    }
    this.showLogin();
    this.toast(AppStrings.text(TextId.LockedTitle, this.language()));
    return false;
  }

  private requirePermission(permission: Permission, labelId: TextId): boolean {
    if (!this.ensureSignedIn()) {
      return false;
    }
    if (!this.repository.hasPermission(permission)) {
      this.toast(AppStrings.format(TextId.ToastNoPermission, this.language(),
        AppStrings.text(labelId, this.language())));
      return false;
    }
    return true;
  }

  /* ---------------- 机巢 ---------------- */

  private currentNest(): Nest {
    const nest: Nest | null = this.repository.findNest(this.detailNestId);
    return nest === null ? new Nest() : nest;
  }

  private openDetail(nestId: string): void {
    if (!this.ensureSignedIn()) {
      return;
    }
    this.detailNestId = nestId;
    this.commandResult = '';
    this.commandResultIsError = false;
  }

  private closeDetail(): void {
    this.detailNestId = '';
    this.commandResult = '';
    this.commandResultIsError = false;
  }

  private openAddNest(): void {
    if (!this.requirePermission(Permission.Config, TextId.MenuAddNest)) {
      return;
    }
    this.addNestVisible = true;
  }

  private submitNest(name: string, deviceId: string, longitude: number, latitude: number): void {
    if (!this.requirePermission(Permission.Config, TextId.MenuAddNest)) {
      this.addNestVisible = false;
      return;
    }
    this.repository.addNest(name, deviceId, longitude, latitude);
    this.addNestVisible = false;
    this.syncData();
    this.toast(AppStrings.text(TextId.ToastNestAdded, this.language()));
  }

  private runCommand(command: NestCommand): void {
    if (!this.requirePermission(Permission.Control, TextId.DetailControl)) {
      return;
    }
    const nest: Nest | null = this.repository.findNest(this.detailNestId);
    if (nest === null) {
      return;
    }
    if (nest.mode === WorkMode.Auto) {
      this.getUIContext().showAlertDialog({
        title: AppStrings.text(TextId.DetailAutoConfirmTitle, this.language()),
        message: AppStrings.text(TextId.DetailAutoConfirmMessage, this.language()),
        primaryButton: {
          value: AppStrings.text(TextId.Cancel, this.language()),
          action: () => {
          }
        },
        secondaryButton: {
          value: AppStrings.text(TextId.Confirm, this.language()),
          fontColor: this.scheme().accent,
          action: () => this.executeCommand(command)
        }
      });
      return;
    }
    this.executeCommand(command);
  }

  private executeCommand(command: NestCommand): void {
    const nestId: string = this.detailNestId;
    const requestId: string = 'CMD-' + Date.now().toString().slice(-6);
    this.commandResultIsError = false;
    this.commandResult = AppStrings.format(TextId.DetailPending, this.language(), requestId);
    setTimeout(() => {
      const success: boolean = this.repository.executeCommand(nestId, command);
      if (!success) {
        if (this.detailNestId === nestId) {
          this.commandResult = AppStrings.text(TextId.DetailFailed, this.language());
          this.commandResultIsError = true;
        }
        return;
      }
      this.syncData();
      if (this.detailNestId === nestId) {
        this.commandResult = AppStrings.text(TextId.DetailSuccess, this.language());
      }
    }, 750);
  }

  private deleteNests(nestIds: string[]): void {
    if (!this.requirePermission(Permission.Config, TextId.MenuSelectDelete)) {
      return;
    }
    const removed: number = this.repository.deleteNests(nestIds);
    if (removed > 0) {
      this.syncData();
      this.toast(AppStrings.format(TextId.ToastNestsDeleted, this.language(), removed.toString()));
    }
  }

  private selfCheck(): void {
    if (!this.ensureSignedIn()) {
      return;
    }
    const result = this.repository.runSelfCheck();
    this.syncData();
    this.toast(AppStrings.format(TextId.ToastSelfCheck, this.language(), result.deviceCount.toString(),
      result.alarmCount.toString()));
  }

  private refresh(): void {
    this.syncData();
    this.toast(AppStrings.text(TextId.ToastSynced, this.language()));
  }

  /* ---------------- 告警 ---------------- */

  private markAllRead(): void {
    if (!this.ensureSignedIn()) {
      return;
    }
    const count: number = this.repository.markAllAlertsRead();
    this.syncData();
    this.toast(count > 0 ? AppStrings.text(TextId.ToastAllRead, this.language()) :
      AppStrings.text(TextId.ToastNoUnread, this.language()));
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
    if (!this.requirePermission(Permission.Config, TextId.MenuSelectDelete)) {
      return;
    }
    const removed: number = this.repository.deleteAlerts(alertIds);
    if (removed > 0) {
      this.syncData();
      this.toast(AppStrings.format(TextId.ToastAlertsDeleted, this.language(), removed.toString()));
    }
  }

  /* ---------------- 日志 / 用户 ---------------- */

  private openLogs(): void {
    if (!this.requirePermission(Permission.Audit, TextId.ProfileAuditLogs)) {
      return;
    }
    this.logs = this.repository.listLogs();
    this.logsVisible = true;
  }

  private clearLogs(): void {
    this.getUIContext().showAlertDialog({
      title: AppStrings.text(TextId.LogsClearConfirmTitle, this.language()),
      message: AppStrings.text(TextId.LogsClearConfirmMessage, this.language()),
      primaryButton: {
        value: AppStrings.text(TextId.Cancel, this.language()),
        action: () => {
        }
      },
      secondaryButton: {
        value: AppStrings.text(TextId.LogsClear, this.language()),
        fontColor: this.scheme().danger,
        action: () => {
          this.repository.clearLogs();
          this.logs = this.repository.listLogs();
          this.toast(AppStrings.text(TextId.ToastLogsCleared, this.language()));
        }
      }
    });
  }

  private openUsers(): void {
    if (!this.requirePermission(Permission.ManageUsers, TextId.ProfileUsers)) {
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
    this.toast(AppStrings.text(TextId.ToastAccountSaved, this.language()));
    return result;
  }

  /* ---------------- 偏好设置 ---------------- */

  private setDarkMode(dark: boolean): void {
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
    if (this.mainWindow === null) {
      return;
    }
    WindowStyler.apply(this.mainWindow, dark);
    WindowStyler.setBackground(this.mainWindow, this.scheme().pageBackground);
  }

  private toggleLanguage(): void {
    const next: Language = this.language() === Language.Chinese ? Language.English : Language.Chinese;
    this.repository.setLanguage(next);
    this.languageCode = next;
  }

  private setNotifications(enabled: boolean): void {
    this.repository.setNotificationEnabled(enabled);
    this.notificationsEnabled = enabled;
  }

  private showAbout(): void {
    this.getUIContext().showAlertDialog({
      title: AppStrings.text(TextId.ProfileAboutTitle, this.language()),
      message: AppStrings.text(TextId.ProfileAboutMessage, this.language()),
      confirm: {
        value: AppStrings.text(TextId.Ok, this.language()),
        action: () => {
        }
      }
    });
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

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      MainShell({
        signedIn: this.signedIn,
        username: this.username,
        displayName: this.displayName,
        role: this.role,
        nests: this.nests,
        alerts: this.alerts,
        notificationsEnabled: this.notificationsEnabled,
        followSystemTheme: this.followSystemTheme,
        topInset: this.safeTop,
        bottomInset: this.safeBottom,
        onSignIn: () => this.showLogin(),
        onAddNest: () => this.openAddNest(),
        onOpenDetail: (nestId: string) => this.openDetail(nestId),
        onReadAlert: (alertId: string) => this.markAlertRead(alertId),
        onResolveAlert: (alertId: string) => this.resolveAlert(alertId),
        onMarkAllRead: () => this.markAllRead(),
        onOpenLogs: () => this.openLogs(),
        onOpenUsers: () => this.openUsers(),
        onSignOut: () => this.signOut(),
        onNotificationsChange: (enabled: boolean) => this.setNotifications(enabled),
        onThemeChange: (dark: boolean) => this.setDarkMode(dark),
        onFollowSystemChange: (enabled: boolean) => this.setFollowSystemTheme(enabled),
        onToggleLanguage: () => this.toggleLanguage(),
        onAbout: () => this.showAbout(),
        onToast: (message: string) => this.toast(message),
        onSelfCheck: () => this.selfCheck(),
        onRefresh: () => this.refresh(),
        onDeleteNests: (nestIds: string[]) => this.deleteNests(nestIds),
        onDeleteAlerts: (alertIds: string[]) => this.deleteAlerts(alertIds)
      })

      if (this.loginVisible) {
        Stack({ alignContent: Alignment.Bottom }) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor(this.scheme().scrim)
            .onClick(() => this.hideLogin())
            .transition(TransitionEffect.OPACITY.animation({ duration: 200 }))

          LoginSheet({
            bottomInset: this.safeBottom,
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
          bottomInset: this.safeBottom,
          onCancel: () => {
            this.addNestVisible = false;
          },
          onSubmit: (name: string, deviceId: string, longitude: number, latitude: number) =>
          this.submitNest(name, deviceId, longitude, latitude)
        })
      }

      if (this.detailNestId.length > 0) {
        NestDetailPage({
          nest: this.currentNest(),
          topInset: this.safeTop,
          bottomInset: this.safeBottom,
          resultText: this.commandResult,
          resultError: this.commandResultIsError,
          onClose: () => this.closeDetail(),
          onCommand: (command: NestCommand) => this.runCommand(command)
        })
          .transition(TransitionEffect.translate({ x: '100%' }).animation({ duration: 260, curve: Curve.EaseOut }))
      }

      if (this.logsVisible) {
        LogsPage({
          logs: this.logs,
          topInset: this.safeTop,
          bottomInset: this.safeBottom,
          onBack: () => {
            this.logsVisible = false;
          },
          onClear: () => this.clearLogs()
        })
      }

      if (this.usersVisible) {
        UsersPage({
          users: this.accounts,
          topInset: this.safeTop,
          bottomInset: this.safeBottom,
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
            bottomOffset: this.detailNestId.length > 0 ? 48 : 108 + this.safeBottom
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
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
