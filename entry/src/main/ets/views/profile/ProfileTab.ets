import { AlertRecord, AlertState } from '../../model/Alert';
import { Nest, NestStatus } from '../../model/Nest';
import { UserRole } from '../../model/User';
import { roleText } from '../../common/Formatters';
import { AppConstants } from '../../common/AppConstants';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { SearchField } from '../../components/SearchField';
import { SettingRow } from '../../components/SettingRow';
import { SettingSwitchRow } from '../../components/SettingSwitchRow';

/** 我的：账号卡片、统计与设置分组。 */
@Component
export struct ProfileTab {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop username: string = '';
  @Prop displayName: string = '';
  @Prop role: UserRole = UserRole.User;
  @Prop nests: Nest[] = [];
  @Prop alerts: AlertRecord[] = [];
  @Prop notificationsEnabled: boolean = true;
  @Prop followSystemTheme: boolean = true;
  @Prop signedIn: boolean = false;
  /** 设备接入状态文案。 */
  @Prop linkText: string = 'MQTT 未连接';
  onOpenLink: () => void = () => {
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

  @State private query: string = '';

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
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

  private pendingAlertCount(): number {
    let count: number = 0;
    for (const alert of this.alerts) {
      if (alert.state === AlertState.Pending) {
        count += 1;
      }
    }
    return count;
  }

  private matches(label: string): boolean {
    const keyword: string = this.query.trim().toLowerCase();
    return keyword.length === 0 || label.toLowerCase().includes(keyword);
  }

  private displayNameText(): string {
    return this.displayName.length > 0 ? this.displayName : roleText(this.role);
  }

  build() {
    Column() {
      SearchField({
        value: this.query,
        placeholder: '搜索设置项',
        onValueChange: (value: string) => this.query = value
      })

      Row({ space: Dimens.GAP_MD }) {
        Text(this.displayNameText().substring(0, 1))
          .width(Dimens.AVATAR_SIZE)
          .height(Dimens.AVATAR_SIZE)
          .textAlign(TextAlign.Center)
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .borderRadius(Dimens.AVATAR_SIZE / 2)
          .linearGradient({
            angle: 135,
            colors: [[this.scheme().avatarGradientStart, 0], [this.scheme().avatarGradientEnd, 1]]
          })

        Column() {
          Text(this.displayNameText())
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
          Text(this.username.length > 0 ? this.username : '未登录 · 点击登录')
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.scheme().textTertiary)
            .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text(roleText(this.role))
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().accent)
          .padding({ left: 9, right: 9, top: 4, bottom: 4 })
          .borderRadius(Dimens.RADIUS_PILL)
          .backgroundColor(this.scheme().accentSoft)
      }
      .width('100%')
      .padding(Dimens.CARD_PADDING)
      .borderRadius(Dimens.CARD_RADIUS)
      .backgroundColor(this.scheme().surface)
      .border({ width: 1, color: this.scheme().border })
      .margin({ top: Dimens.GAP_MD })
      .onClick(() => {
        if (this.signedIn) {
          this.onToast('账号信息由管理员维护');
        } else {
          this.onSignIn();
        }
      })

      Row() {
        this.statistic(this.nests.length.toString(), '我的机巢')
        this.statistic(this.onlineCount().toString(), '在线')
        this.statistic(this.pendingAlertCount().toString(),
          '未处理告警',
          this.pendingAlertCount() > 0 ? this.scheme().danger : this.scheme().textPrimary)
      }
      .width('100%')
      .padding({ top: Dimens.GAP_MD, bottom: Dimens.GAP_MD })
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .backgroundColor(this.scheme().surface)
      .border({ width: 1, color: this.scheme().border })
      .margin({ top: Dimens.GAP_SM })

      if (this.matches('告警通知') ||
        this.matches('深色模式') ||
        this.matches('跟随系统')) {
        Column() {
          SettingSwitchRow({
            symbol: $r('sys.symbol.bell'),
            iconColor: this.scheme().iconBlue,
            label: '告警通知',
            isOn: this.notificationsEnabled,
            onSwitch: (enabled: boolean) => this.onNotificationsChange(enabled)
          })
          this.divider()
          SettingSwitchRow({
            symbol: $r('sys.symbol.moon'),
            iconColor: this.scheme().iconIndigo,
            label: '深色模式',
            isOn: this.themeMode === ThemeMode.Dark,
            onSwitch: (dark: boolean) => this.onThemeChange(dark)
          })
          this.divider()
          SettingSwitchRow({
            symbol: $r('sys.symbol.gearshape'),
            iconColor: this.scheme().iconSlate,
            label: '跟随系统',
            isOn: this.followSystemTheme,
            onSwitch: (enabled: boolean) => this.onFollowSystemChange(enabled)
          })
        }
        .width('100%')
        .borderRadius(Dimens.RADIUS_MEDIUM)
        .backgroundColor(this.scheme().surface)
        .border({ width: 1, color: this.scheme().border })
        .clip(true)
        .margin({ top: Dimens.GAP_MD })
      }

      if (this.role === UserRole.Admin &&
        (this.matches('后台日志') ||
          this.matches('用户管理') ||
          this.matches('消息服务'))) {
        Column() {
          SettingRow({
            symbol: $r('sys.symbol.list_bullet'),
            iconColor: this.scheme().iconCyan,
            label: '后台日志',
            onTap: () => this.onOpenLogs()
          })
          this.divider()
          SettingRow({
            symbol: $r('sys.symbol.person_2'),
            iconColor: this.scheme().iconViolet,
            label: '用户管理',
            onTap: () => this.onOpenUsers()
          })
          this.divider()
          SettingRow({
            symbol: $r('sys.symbol.wifi'),
            iconColor: this.scheme().iconSky,
            label: '设备接入',
            value: this.linkText,
            onTap: () => this.onOpenLink()
          })
        }
        .width('100%')
        .borderRadius(Dimens.RADIUS_MEDIUM)
        .backgroundColor(this.scheme().surface)
        .border({ width: 1, color: this.scheme().border })
        .clip(true)
        .margin({ top: Dimens.GAP_MD })
      }

      if (this.matches('关于系统') ||
        this.matches('退出登录')) {
        Column() {
          SettingRow({
            symbol: $r('sys.symbol.info_circle'),
            iconColor: this.scheme().iconSlate,
            label: '关于系统',
            onTap: () => this.onAbout()
          })
          this.divider()
          SettingRow({
            symbol: $r('sys.symbol.power'),
            iconColor: this.scheme().iconRed,
            label: '退出登录',
            showChevron: false,
            danger: true,
            onTap: () => this.onSignOut()
          })
        }
        .width('100%')
        .borderRadius(Dimens.RADIUS_MEDIUM)
        .backgroundColor(this.scheme().surface)
        .border({ width: 1, color: this.scheme().border })
        .clip(true)
        .margin({ top: Dimens.GAP_MD })
      }

      Text('无人机机巢管控系统 · 版本 ' + AppConstants.APP_VERSION)
        .width('100%')
        .textAlign(TextAlign.Center)
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: Dimens.GAP_XL })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  statistic(value: string, label: string, color: string = '') {
    Column() {
      Text(value)
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor(color.length > 0 ? color : this.scheme().textPrimary)
      Text(label)
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: 2 })
    }
    .layoutWeight(1)
  }

  @Builder
  divider() {
    Divider()
      .strokeWidth(1)
      .color(this.scheme().divider)
      .margin({ left: 56, right: Dimens.CARD_PADDING })
  }
}
