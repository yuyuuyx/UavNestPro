
import { AlertRecord, AlertState } from '../../model/Alert';
import { Nest, NestStatus } from '../../model/Nest';
import { UserRole } from '../../model/User';
import { roleText } from '../../common/Formatters';
import { LogKind } from '../../model/AuditLog';
import { AppConstants } from '../../common/AppConstants';
import { AppRepository } from '../../data/AppRepository';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';

/**
 * 我的页面：头像 / 账号信息、运行概览、功能与服务、底部菜单。
 */
@Component
export struct ProfileTab {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop username: string = '';
  @Prop displayName: string = '';
  @Prop avatarUri: string = '';
  @Prop role: UserRole = UserRole.Visitor;
  @Prop nests: Nest[] = [];
  @Prop alerts: AlertRecord[] = [];
  @Prop notificationsEnabled: boolean = true;
  @Prop followSystemTheme: boolean = true;
  @Prop signedIn: boolean = false;
  /** 当前是否处于选中页签。 */
  @Prop @Watch('onActiveChanged') active: boolean = false;
  /** 本次切换是否播放卡片入场动画；滑动切换时为 false。 */
  @StorageLink('revealAnimate') animateReveal: boolean = true;
  /** 页签切换令牌，变化时触发方向性分段入场。 */
  @Prop @Watch('onRevealTokenChanged') revealToken: number = 0;
  /** 页签切换方向：1 = 从左进入，-1 = 从右进入。 */
  @Prop revealDirection: number = 0;
  @State private revealStage: number = 0;
  @State private entranceDirection: number = 0;
  private revealTimers: number[] = [];
  private hasAppeared: boolean = false;
  @Prop linkText: string = 'MQTT 未连接';
  onOpenLink: () => void = () => {
  };
  onEditNestData: () => void = () => {
  };
  onSignIn: () => void = () => {
  };
  onOpenLogs: () => void = () => {
  };
  onOpenUsers: () => void = () => {
  };
  onSignOut: () => void = () => {
  };
  onNotificationsChange: (enabled: boolean) => void = () => {
  };
  onThemeChange: (dark: boolean) => void = () => {
  };
  onFollowSystemChange: (enabled: boolean) => void = () => {
  };
  onAbout: () => void = () => {
  };
  onToast: (message: string) => void = () => {
  };
  onOpenAlertSettings: () => void = () => {
  };
  onOpenProfileEdit: () => void = () => {
  };
  onOpenAccountSecurity: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  aboutToAppear(): void {
    if (this.active) {
      this.startReveal(this.revealDirection, 0);
    }
    this.hasAppeared = true;
  }

  aboutToDisappear(): void {
    for (const timer of this.revealTimers) {
      clearTimeout(timer);
    }
    this.revealTimers = [];
  }

  private onActiveChanged(): void {
    if (!this.active) {
      this.cancelReveal();
      this.revealStage = 6;
      return;
    }
    if (!this.hasAppeared) {
      return;
    }
    if (!this.animateReveal) {
      this.cancelReveal();
      this.revealStage = 6;
      return;
    }
    setTimeout(() => {
      if (this.active) {
        this.startReveal(this.revealDirection, 40);
      }
    }, 0);
  }

  private cancelReveal(): void {
    for (const timer of this.revealTimers) {
      clearTimeout(timer);
    }
    this.revealTimers = [];
  }

  private onRevealTokenChanged(): void {
    if (!this.active) {
      return;
    }
    setTimeout(() => {
      if (this.active) {
        this.startReveal(this.revealDirection, 40);
      }
    }, 0);
  }

  private startReveal(direction: number, delay: number): void {
    for (const timer of this.revealTimers) {
      clearTimeout(timer);
    }
    this.revealTimers = [];
    this.entranceDirection = direction;
    this.revealStage = 0;
    const step: number = direction === 0 ? 110 : 80;
    for (let index = 1; index <= 6; index += 1) {
      const timer: number = setTimeout(() => {
        this.getUIContext().animateTo({ duration: 300, curve: Curve.FastOutSlowIn }, () => {
          this.revealStage = index;
        });
      }, delay + index * step);
      this.revealTimers.push(timer);
    }
  }

  private revealVisible(index: number): boolean {
    return this.revealStage > index;
  }

  private revealOpacity(index: number): number {
    return this.revealVisible(index) ? 1 : 0;
  }

  private revealOffsetX(index: number): number {
    if (this.entranceDirection === 0 || this.revealVisible(index)) {
      return 0;
    }
    return this.entranceDirection > 0 ? -26 : 26;
  }

  private revealOffsetY(index: number): number {
    if (this.entranceDirection !== 0) {
      return 0;
    }
    return this.revealVisible(index) ? 0 : 24;
  }

  private revealScale(index: number): number {
    return this.revealVisible(index) ? 1 : 0.97;
  }

  private onlineCount(): number {
    let count: number = 0;
    for (const nest of this.nests) {
      if (nest.status === NestStatus.Online || nest.status === NestStatus.Charging) {
        count += 1;
      }
    }
    return count;
  }

  private healthText(): string {
    if (this.nests.length === 0) {
      return '100%';
    }
    return Math.round(this.onlineCount() * 100 / this.nests.length).toString() + '%';
  }

  private runHoursText(): string {
    const start: number = AppRepository.getInstance().getSafeStartTime();
    const hours: number = Math.max(0, Math.floor((Date.now() - start) / 3600000));
    return hours.toString() + 'h';
  }

  /** 统计用户操纵 / 处置类操作次数，不含系统启动与登录登出。 */
  private operationCount(): number {
    let count: number = 0;
    for (const log of AppRepository.getInstance().listLogs()) {
      if (log.kind === LogKind.SystemStarted || log.kind === LogKind.LoginSucceeded ||
        log.kind === LogKind.LoginFailed || log.kind === LogKind.SignedOut) {
        continue;
      }
      count += 1;
    }
    return count;
  }

  private profileName(): string {
    if (!this.signedIn) {
      return '未登录';
    }
    if (this.displayName.length > 0) {
      return this.displayName;
    }
    return this.username.length > 0 ? this.username : '用户';
  }

  private roleColor(): string {
    if (this.role === UserRole.Admin) {
      return this.scheme().accent;
    }
    if (this.role === UserRole.Operator) {
      return this.scheme().success;
    }
    return this.scheme().textSecondary;
  }

  private roleSoft(): string {
    if (this.role === UserRole.Admin) {
      return this.scheme().accentSoft;
    }
    if (this.role === UserRole.Operator) {
      return this.scheme().successSoft;
    }
    return this.scheme().surfaceMuted;
  }

  private avatarText(): string {
    const name: string = this.profileName();
    return name.length > 0 ? name.substring(0, 1).toUpperCase() : '?';
  }

  build() {
    Column() {
      Column() {
        Stack({ alignContent: Alignment.Bottom }) {
          Stack({ alignContent: Alignment.Center }) {
            if (this.avatarUri.length > 0) {
              Image(this.avatarUri)
                .width(92)
                .height(92)
                .objectFit(ImageFit.Cover)
            } else {
              Text(this.avatarText())
                .fontSize(36)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.White)
            }
          }
          .width(92)
          .height(92)
          .borderRadius(46)
          .linearGradient({
            angle: 135,
            colors: [[this.scheme().avatarGradientStart, 0], [this.scheme().avatarGradientEnd, 1]]
          })

          Row() {
            Text('编辑')
              .fontSize(10)
              .fontColor(Color.White)
          }
          .width('100%')
          .height(22)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('rgba(0, 0, 0, 0.45)')
        }
        .width(92)
        .height(92)
        .borderRadius(46)
        .clip(true)

        Text(this.profileName())
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
          .margin({ top: 12 })

        Row({ space: 8 }) {
          if (this.signedIn) {
            Text(roleText(this.role))
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.roleColor())
              .padding({ left: 9, right: 9, top: 3, bottom: 3 })
              .borderRadius(Dimens.RADIUS_PILL)
              .backgroundColor(this.roleSoft())
          } else {
            Text('点击登录')
              .fontSize(12)
              .fontColor(this.scheme().textTertiary)
          }
        }
        .margin({ top: 6 })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ top: 8, bottom: 4 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
      .onClick(() => {
        if (this.signedIn) {
          this.onToast('账号信息由管理员维护');
        } else {
          this.onSignIn();
        }
      })
      .opacity(this.revealOpacity(0))
      .translate({ x: this.revealOffsetX(0), y: this.revealOffsetY(0) })

      Row({ space: 8 }) {
        this.statCard($r('sys.symbol.house'), '我的机巢', this.nests.length.toString(),
          this.scheme().iconBlue, this.scheme().accentSoft)
        this.statCard($r('sys.symbol.arrow_clockwise'), '运行时长', this.runHoursText(),
          this.scheme().iconIndigo, this.scheme().accentSoft)
        this.statCard($r('sys.symbol.checkmark_circle'), '设备健康度', this.healthText(),
          this.scheme().success, this.scheme().successSoft)
        this.statCard($r('sys.symbol.bolt'), '操纵次数', this.operationCount().toString(),
          this.scheme().warning, this.scheme().warningSoft)
      }
      .width('100%')
      .margin({ top: 16 })
      .opacity(this.revealOpacity(1))
      .translate({ x: this.revealOffsetX(1), y: this.revealOffsetY(1) })

      Column({ space: 12 }) {
        this.sectionHeader('常用管理', 'MANAGEMENT')
        Row({ space: 4 }) {
          this.featureItem($r('sys.symbol.house'), '设备管理',
            this.scheme().iconBlue, this.scheme().accentSoft, () => this.onEditNestData())
          this.featureItem($r('sys.symbol.bell'), '告警设置',
            this.scheme().danger, this.scheme().dangerSoft,
            () => this.onOpenAlertSettings())
          this.featureItem($r('sys.symbol.location_up_fill'), '地图设置',
            this.scheme().success, this.scheme().successSoft,
            () => this.onToast('地图设置请在首页地图页操作'))
          this.featureItem($r('sys.symbol.person_2'), '权限管理',
            this.scheme().iconViolet, this.scheme().accentSoft, () => this.openUsers())
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 14, bottom: 12 })
      .borderRadius(18)
      .backgroundColor(this.scheme().surface)
      .border({ width: 1, color: this.scheme().border })
      .shadow({ radius: 12, color: this.scheme().shadow, offsetX: 0, offsetY: 4 })
      .margin({ top: 14 })
      .opacity(this.revealOpacity(2))
      .translate({ x: this.revealOffsetX(2), y: this.revealOffsetY(2) })

      Column({ space: 12 }) {
        this.sectionHeader('系统服务', 'SYSTEM SERVICES')
        Row({ space: 4 }) {
          this.featureItem($r('sys.symbol.doc_text'), '数据导出',
            this.scheme().iconCyan, this.scheme().accentSoft,
            () => this.onToast('数据导出功能开发中'))
          this.featureItem($r('sys.symbol.lightbulb'), '消息通知',
            this.scheme().warning, this.scheme().warningSoft, () => this.toggleNotifications())
          this.featureItem($r('sys.symbol.gearshape'), '系统设置',
            this.scheme().iconViolet, this.scheme().accentSoft,
            () => this.onOpenLink())
          this.featureItem($r('sys.symbol.checkmark_circle'), '帮助中心',
            this.scheme().success, this.scheme().successSoft, () => this.onAbout())
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 14, bottom: 12 })
      .borderRadius(18)
      .backgroundColor(this.scheme().surface)
      .border({ width: 1, color: this.scheme().border })
      .shadow({ radius: 12, color: this.scheme().shadow, offsetX: 0, offsetY: 4 })
      .margin({ top: 12 })
      .opacity(this.revealOpacity(3))
      .translate({ x: this.revealOffsetX(3), y: this.revealOffsetY(3) })

      Text('账号与安全')
        .width('100%')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)
        .margin({ top: 18, bottom: 8 })
        .opacity(this.revealOpacity(4))
        .translate({ x: this.revealOffsetX(4), y: this.revealOffsetY(4) })

      Column() {
        this.accountRow($r('sys.symbol.person_2'), '个人资料', '修改昵称与头像', '',
          () => this.onOpenProfileEdit())
        this.groupDivider()
        this.accountRow($r('sys.symbol.checkmark_circle'), '账号安全', '密码修改与安全设置', '',
          () => this.onOpenAccountSecurity())
        this.groupDivider()
        this.accountRow($r('sys.symbol.gearshape'), '角色与权限', '查看当前账号权限', '',
          () => this.openUsers())
      }
      .width('100%')
      .borderRadius(18)
      .backgroundColor(this.scheme().surface)
      .border({ width: 1, color: this.scheme().border })
      .clip(true)
      .shadow({ radius: 12, color: this.scheme().shadow, offsetX: 0, offsetY: 4 })
      .opacity(this.revealOpacity(4))
      .translate({ x: this.revealOffsetX(4), y: this.revealOffsetY(4) })

      Text('应用与支持')
        .width('100%')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)
        .margin({ top: 16, bottom: 8 })
        .opacity(this.revealOpacity(5))
        .translate({ x: this.revealOffsetX(5), y: this.revealOffsetY(5) })

      Column() {
        this.accountRow($r('sys.symbol.doc_text'), '关于应用', '版本信息与应用介绍',
          AppConstants.APP_VERSION, () => this.onAbout())
        this.groupDivider()
        this.accountRow($r('sys.symbol.list_bullet'), '后台日志', '运行记录与 MQTT 日志', '',
          () => this.onOpenLogs())
        this.groupDivider()
        this.accountRow($r('sys.symbol.lightbulb'), '意见反馈', '提交问题与建议', '',
          () => this.onToast('感谢反馈，我们会尽快处理'))
        this.groupDivider()
        this.accountRow($r('sys.symbol.arrow_clockwise'), '检查更新', '检查最新版本', '',
          () => this.onToast('当前已是最新版本 ' + AppConstants.APP_VERSION))
        this.groupDivider()
        this.accountRow($r('sys.symbol.power'), '退出登录', '安全退出当前账号', '',
          () => this.onSignOut())
      }
      .width('100%')
      .borderRadius(18)
      .backgroundColor(this.scheme().surface)
      .border({ width: 1, color: this.scheme().border })
      .clip(true)
      .shadow({ radius: 12, color: this.scheme().shadow, offsetX: 0, offsetY: 4 })
      .margin({ bottom: 20 })
      .opacity(this.revealOpacity(5))
      .translate({ x: this.revealOffsetX(5), y: this.revealOffsetY(5) })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  private openUsers(): void {
    if (this.role === UserRole.Admin) {
      this.onOpenUsers();
    } else {
      this.onToast('仅管理员可管理权限');
    }
  }

  private toggleNotifications(): void {
    this.onNotificationsChange(!this.notificationsEnabled);
    this.onToast(this.notificationsEnabled ? '消息通知已关闭' : '消息通知已开启');
  }

  @Builder
  private statCard(symbol: Resource, label: string, value: string, color: string, background: string) {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph(symbol)
          .fontSize(18)
          .fontColor([color])
      }
      .width(32)
      .height(32)
      .borderRadius(10)
      .backgroundColor(background)

      Text(value)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(color)
        .maxLines(1)
        .margin({ top: 6 })

      Text(label)
        .fontSize(10)
        .fontColor(this.scheme().textTertiary)
        .maxLines(1)
        .margin({ top: 2 })
    }
    .layoutWeight(1)
    .height(100)
    .padding({ left: 4, right: 4, top: 10, bottom: 8 })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .borderRadius(16)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 8, color: this.scheme().shadow, offsetX: 0, offsetY: 2 })
  }

  @Builder
  private sectionHeader(title: string, english: string) {
    Row() {
      Text(title)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private featureItem(symbol: Resource, label: string, color: string, background: string,
    action: () => void) {
    Column({ space: 8 }) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph(symbol)
          .fontSize(24)
          .fontColor([color])
      }
      .width(52)
      .height(52)
      .borderRadius(16)
      .backgroundColor(background)

      Text(label)
        .fontSize(11)
        .fontColor(this.scheme().textPrimary)
        .maxLines(1)
    }
    .layoutWeight(1)
    .height(92)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
    .onClick(action)
  }

  @Builder
  private accountRow(symbol: Resource, title: string, subtitle: string, value: string,
    action: () => void) {
    Row({ space: 12 }) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph(symbol)
          .fontSize(18)
          .fontColor([this.scheme().textSecondary])
      }
      .width(36)
      .height(36)
      .borderRadius(18)
      .backgroundColor(this.scheme().surfaceMuted)

      Column({ space: 3 }) {
        Text(title)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      if (value.length > 0) {
        Text(value)
          .fontSize(11)
          .fontColor(this.scheme().textTertiary)
          .maxLines(1)
      }

      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(12)
        .fontColor([this.scheme().textDisabled])
    }
    .width('100%')
    .height(54)
    .padding({ left: 14, right: 14 })
    .alignItems(VerticalAlign.Center)
    .accessibilityText(subtitle.length > 0 ? title + '，' + subtitle : title)
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
    .onClick(action)
  }

  @Builder
  private groupDivider() {
    Divider()
      .strokeWidth(1)
      .color(this.scheme().divider)
      .margin({ left: 62, right: 14 })
  }
}