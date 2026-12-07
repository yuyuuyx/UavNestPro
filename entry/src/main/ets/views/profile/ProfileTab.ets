import { AppStrings, Language, languageOf } from '../../localization/AppStrings';
import { TextId } from '../../localization/TextId';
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
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop username: string = '';
  @Prop displayName: string = '';
  @Prop role: UserRole = UserRole.User;
  @Prop nests: Nest[] = [];
  @Prop alerts: AlertRecord[] = [];
  @Prop notificationsEnabled: boolean = true;
  @Prop followSystemTheme: boolean = true;
  @Prop signedIn: boolean = false;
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
  onToggleLanguage: () => void = () => {
  };
  onAbout: () => void = () => {
  };
  onToast: (message: string) => void = () => {
  };

  @State private query: string = '';

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private language(): Language {
    return languageOf(this.languageCode);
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
    return this.displayName.length > 0 ? this.displayName : roleText(this.role, this.language());
  }

  build() {
    Column() {
      SearchField({
        value: this.query,
        placeholder: AppStrings.text(TextId.ProfileSearchPlaceholder, this.language()),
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
          Text(this.username.length > 0 ? this.username :
            AppStrings.text(TextId.SubtitleProfileGuest, this.language()))
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.scheme().textTertiary)
            .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text(roleText(this.role, this.language()))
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
          this.onToast(AppStrings.text(TextId.ToastAccountManaged, this.language()));
        } else {
          this.onSignIn();
        }
      })

      Row() {
        this.statistic(this.nests.length.toString(), AppStrings.text(TextId.ProfileStatNests, this.language()))
        this.statistic(this.onlineCount().toString(), AppStrings.text(TextId.ProfileStatOnline, this.language()))
        this.statistic(this.pendingAlertCount().toString(),
          AppStrings.text(TextId.ProfileStatPending, this.language()),
          this.pendingAlertCount() > 0 ? this.scheme().danger : this.scheme().textPrimary)
      }
      .width('100%')
      .padding({ top: Dimens.GAP_MD, bottom: Dimens.GAP_MD })
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .backgroundColor(this.scheme().surface)
      .border({ width: 1, color: this.scheme().border })
      .margin({ top: Dimens.GAP_SM })

      if (this.matches(AppStrings.text(TextId.ProfileNotifications, this.language())) ||
        this.matches(AppStrings.text(TextId.ProfileDarkMode, this.language())) ||
        this.matches(AppStrings.text(TextId.ProfileFollowSystem, this.language())) ||
        this.matches(AppStrings.text(TextId.ProfileLanguage, this.language()))) {
        Column() {
          SettingSwitchRow({
            symbol: $r('sys.symbol.bell'),
            iconColor: this.scheme().iconBlue,
            label: AppStrings.text(TextId.ProfileNotifications, this.language()),
            isOn: this.notificationsEnabled,
            onSwitch: (enabled: boolean) => this.onNotificationsChange(enabled)
          })
          this.divider()
          SettingSwitchRow({
            symbol: $r('sys.symbol.moon'),
            iconColor: this.scheme().iconIndigo,
            label: AppStrings.text(TextId.ProfileDarkMode, this.language()),
            isOn: this.themeMode === ThemeMode.Dark,
            onSwitch: (dark: boolean) => this.onThemeChange(dark)
          })
          this.divider()
          SettingSwitchRow({
            symbol: $r('sys.symbol.gearshape'),
            iconColor: this.scheme().iconSlate,
            label: AppStrings.text(TextId.ProfileFollowSystem, this.language()),
            isOn: this.followSystemTheme,
            onSwitch: (enabled: boolean) => this.onFollowSystemChange(enabled)
          })
          this.divider()
          SettingRow({
            symbol: $r('sys.symbol.character_book'),
            iconColor: this.scheme().iconGreen,
            label: AppStrings.text(TextId.ProfileLanguage, this.language()),
            value: AppStrings.text(TextId.LanguageValue, this.language()),
            onTap: () => this.onToggleLanguage()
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
        (this.matches(AppStrings.text(TextId.ProfileAuditLogs, this.language())) ||
          this.matches(AppStrings.text(TextId.ProfileUsers, this.language())) ||
          this.matches(AppStrings.text(TextId.ProfileMqtt, this.language())))) {
        Column() {
          SettingRow({
            symbol: $r('sys.symbol.list_bullet'),
            iconColor: this.scheme().iconCyan,
            label: AppStrings.text(TextId.ProfileAuditLogs, this.language()),
            onTap: () => this.onOpenLogs()
          })
          this.divider()
          SettingRow({
            symbol: $r('sys.symbol.person_2'),
            iconColor: this.scheme().iconViolet,
            label: AppStrings.text(TextId.ProfileUsers, this.language()),
            onTap: () => this.onOpenUsers()
          })
          this.divider()
          SettingRow({
            symbol: $r('sys.symbol.wifi'),
            iconColor: this.scheme().iconSky,
            label: AppStrings.text(TextId.ProfileMqtt, this.language()),
            value: AppStrings.text(TextId.MqttConnected, this.language()),
            showChevron: false,
            onTap: () => this.onToast(AppStrings.text(TextId.ToastMqttOk, this.language()))
          })
        }
        .width('100%')
        .borderRadius(Dimens.RADIUS_MEDIUM)
        .backgroundColor(this.scheme().surface)
        .border({ width: 1, color: this.scheme().border })
        .clip(true)
        .margin({ top: Dimens.GAP_MD })
      }

      if (this.matches(AppStrings.text(TextId.ProfileAbout, this.language())) ||
        this.matches(AppStrings.text(TextId.ProfileSignOut, this.language()))) {
        Column() {
          SettingRow({
            symbol: $r('sys.symbol.info_circle'),
            iconColor: this.scheme().iconSlate,
            label: AppStrings.text(TextId.ProfileAbout, this.language()),
            onTap: () => this.onAbout()
          })
          this.divider()
          SettingRow({
            symbol: $r('sys.symbol.power'),
            iconColor: this.scheme().iconRed,
            label: AppStrings.text(TextId.ProfileSignOut, this.language()),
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

      Text(AppStrings.text(TextId.AppName, this.language()) + ' · ' +
        AppStrings.text(TextId.AppVersion, this.language()) + ' ' + AppConstants.APP_VERSION)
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
