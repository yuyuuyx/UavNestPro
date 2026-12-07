import { AppStrings, Language, languageOf } from '../../localization/AppStrings';
import { TextId } from '../../localization/TextId';
import { AlertRecord } from '../../model/Alert';
import { Nest } from '../../model/Nest';
import { UserRole } from '../../model/User';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { AppIconButton } from '../../components/AppIconButton';
import { AppButton, ButtonKind } from '../../components/AppButton';
import { HomeTab } from '../home/HomeTab';
import { MapTab } from '../map/MapTab';
import { AlertsTab } from '../alerts/AlertsTab';
import { ProfileTab } from '../profile/ProfileTab';

/** 主界面页签。 */
enum MainTab {
  Home = 0,
  Map = 1,
  Alerts = 2,
  Profile = 3
}

/** 主界面骨架：固定标题栏 + 内容滚动区 + 悬浮底栏 + 更多菜单。 */
@Component
export struct MainShell {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop @Watch('onSignedInChanged') signedIn: boolean = false;
  @Prop username: string = '';
  @Prop displayName: string = '';
  @Prop role: UserRole = UserRole.User;
  @Prop nests: Nest[] = [];
  @Prop alerts: AlertRecord[] = [];
  @Prop notificationsEnabled: boolean = true;
  @Prop followSystemTheme: boolean = true;
  @Prop topInset: number = 0;
  @Prop bottomInset: number = 0;

  onSignIn: () => void = () => {
  };
  onAddNest: () => void = () => {
  };
  onOpenDetail: (nestId: string) => void = () => {
  };
  onReadAlert: (alertId: string) => void = () => {
  };
  onResolveAlert: (alertId: string) => void = () => {
  };
  onMarkAllRead: () => void = () => {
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
  onSelfCheck: () => void = () => {
  };
  onRefresh: () => void = () => {
  };
  onDeleteNests: (nestIds: string[]) => void = () => {
  };
  onDeleteAlerts: (alertIds: string[]) => void = () => {
  };

  @State private activeTab: MainTab = MainTab.Home;
  @State private menuVisible: boolean = false;
  @State private searchMode: boolean = false;
  @State private query: string = '';
  @State private selectMode: boolean = false;
  @State private selectedIds: string[] = [];

  private readonly scroller: Scroller = new Scroller();

  onSignedInChanged(): void {
    this.activeTab = MainTab.Home;
    this.exitSelect();
    this.searchMode = false;
    this.query = '';
    if (!this.signedIn) {
      this.menuVisible = false;
    }
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private language(): Language {
    return languageOf(this.languageCode);
  }

  private canConfigure(): boolean {
    return this.role === UserRole.Admin;
  }

  private unreadAlerts(): number {
    let count: number = 0;
    for (const alert of this.alerts) {
      if (!alert.read) {
        count += 1;
      }
    }
    return count;
  }

  private title(): string {
    if (this.activeTab === MainTab.Map) {
      return AppStrings.text(TextId.TitleMap, this.language());
    }
    if (this.activeTab === MainTab.Alerts) {
      return AppStrings.text(TextId.TitleAlerts, this.language());
    }
    if (this.activeTab === MainTab.Profile) {
      return AppStrings.text(TextId.TitleProfile, this.language());
    }
    return AppStrings.text(TextId.TitleHome, this.language());
  }

  private subtitle(): string {
    if (this.activeTab === MainTab.Map) {
      return AppStrings.text(TextId.SubtitleMap, this.language());
    }
    if (this.activeTab === MainTab.Alerts) {
      return AppStrings.text(TextId.SubtitleAlerts, this.language());
    }
    if (this.activeTab === MainTab.Profile) {
      return AppStrings.text(this.signedIn ? TextId.SubtitleProfile : TextId.SubtitleProfileGuest, this.language());
    }
    return AppStrings.text(TextId.SubtitleHome, this.language());
  }

  private isSelected(itemId: string): boolean {
    return this.selectedIds.includes(itemId);
  }

  private toggleSelect(itemId: string): void {
    if (this.isSelected(itemId)) {
      this.selectedIds = this.selectedIds.filter((id: string) => id !== itemId);
    } else {
      this.selectedIds = this.selectedIds.concat([itemId]);
    }
  }

  private enterSelectMode(): void {
    this.selectMode = true;
    this.selectedIds = [];
    this.menuVisible = false;
    this.searchMode = false;
  }

  private exitSelect(): void {
    this.selectMode = false;
    this.selectedIds = [];
  }

  private switchTab(tab: MainTab): void {
    if (this.activeTab === tab) {
      return;
    }
    this.activeTab = tab;
    this.exitSelect();
    this.searchMode = false;
    this.query = '';
    this.scroller.scrollTo({ xOffset: 0, yOffset: 0 });
  }

  private confirmDeleteSelected(): void {
    if (this.selectedIds.length === 0) {
      this.onToast(AppStrings.text(TextId.SelectNothing, this.language()));
      return;
    }
    const count: string = this.selectedIds.length.toString();
    this.getUIContext().showAlertDialog({
      title: AppStrings.text(this.activeTab === MainTab.Alerts ? TextId.SelectDeleteAlertTitle :
        TextId.SelectDeleteNestTitle, this.language()),
      message: AppStrings.format(this.activeTab === MainTab.Alerts ? TextId.SelectDeleteAlertMessage :
        TextId.SelectDeleteNestMessage, this.language(), count),
      primaryButton: {
        value: AppStrings.text(TextId.Cancel, this.language()),
        action: () => {
        }
      },
      secondaryButton: {
        value: AppStrings.text(TextId.SelectDelete, this.language()),
        fontColor: this.scheme().danger,
        action: () => this.deleteSelected()
      }
    });
  }

  private deleteSelected(): void {
    const ids: string[] = this.selectedIds;
    if (this.activeTab === MainTab.Alerts) {
      this.onDeleteAlerts(ids);
    } else {
      this.onDeleteNests(ids);
    }
    this.exitSelect();
  }

  private confirmDeleteOne(itemId: string): void {
    if (!this.canConfigure()) {
      this.onToast(AppStrings.format(TextId.ToastNoPermission, this.language(),
        AppStrings.text(TextId.MenuSelectDelete, this.language())));
      return;
    }
    this.getUIContext().showAlertDialog({
      title: AppStrings.text(this.activeTab === MainTab.Alerts ? TextId.SelectDeleteAlertTitle :
        TextId.SelectDeleteNestTitle, this.language()),
      message: AppStrings.text(this.activeTab === MainTab.Alerts ? TextId.SelectDeleteOneAlert :
        TextId.SelectDeleteOneNest, this.language()),
      primaryButton: {
        value: AppStrings.text(TextId.Cancel, this.language()),
        action: () => {
        }
      },
      secondaryButton: {
        value: AppStrings.text(TextId.SelectDelete, this.language()),
        fontColor: this.scheme().danger,
        action: () => {
          if (this.activeTab === MainTab.Alerts) {
            this.onDeleteAlerts([itemId]);
          } else {
            this.onDeleteNests([itemId]);
          }
        }
      }
    });
  }

  private markAllRead(): void {
    this.menuVisible = false;
    this.onMarkAllRead();
  }

  private openSearch(): void {
    this.menuVisible = false;
    this.activeTab = MainTab.Home;
    this.searchMode = true;
  }

  @Builder
  headerActions() {
    if (this.selectMode) {
      Row({ space: Dimens.GAP_SM }) {
        Text(AppStrings.text(TextId.SelectCancel, this.language()))
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textSecondary)
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .borderRadius(Dimens.RADIUS_PILL)
          .backgroundColor(this.scheme().surface)
          .border({ width: 1, color: this.scheme().border })
          .onClick(() => this.exitSelect())
        AppIconButton({
          symbol: $r('sys.symbol.trash'),
          danger: true,
          buttonSize: Dimens.HEADER_ACTION_SIZE,
          iconSize: Dimens.FONT_TITLE,
          onTap: () => this.confirmDeleteSelected()
        })
      }
    } else if (this.signedIn && (this.activeTab === MainTab.Home || this.activeTab === MainTab.Alerts)) {
      AppIconButton({
        symbol: $r('sys.symbol.more'),
        buttonSize: Dimens.HEADER_ACTION_SIZE,
        iconSize: Dimens.FONT_TITLE,
        onTap: () => this.menuVisible = true
      })
    } else if (this.activeTab === MainTab.Map) {
      AppIconButton({
        symbol: $r('sys.symbol.arrow_clockwise'),
        buttonSize: Dimens.HEADER_ACTION_SIZE,
        iconSize: Dimens.FONT_TITLE,
        onTap: () => this.onRefresh()
      })
    }
  }

  @Builder
  header() {
    Row({ space: Dimens.GAP_MD }) {
      Column() {
        Text(this.title())
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .letterSpacing(0.2)
        if (this.activeTab === MainTab.Home) {
          Row({ space: 7 }) {
            Row()
              .width(8)
              .height(8)
              .borderRadius(4)
              .backgroundColor(this.scheme().statusOnline)
              .shadow({ radius: 6, color: this.scheme().statusOnline, offsetX: 0, offsetY: 0 })
            Text(this.subtitle())
              .fontSize(11)
              .fontColor(this.scheme().textTertiary)
          }
          .margin({ top: 10 })
        } else {
          Text(this.subtitle())
            .fontSize(11)
            .fontColor(this.scheme().textTertiary)
            .margin({ top: 7 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      this.headerActions()
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL,
      top: this.topInset + 8, bottom: Dimens.GAP_SM })
  }

  @Builder
  lockedState() {
    Column({ space: Dimens.GAP_MD }) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph($r('sys.symbol.lock'))
          .fontSize(30)
          .fontColor([this.scheme().accent])
      }
      .width(72)
      .height(72)
      .borderRadius(36)
      .backgroundColor(this.scheme().accentSoft)

      Text(AppStrings.text(TextId.LockedTitle, this.language()))
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.scheme().textPrimary)
      Text(AppStrings.text(TextId.LockedDescription, this.language()))
        .fontSize(Dimens.FONT_SMALL)
        .fontColor(this.scheme().textTertiary)
        .textAlign(TextAlign.Center)
        .lineHeight(18)

      Column() {
        AppButton({
          label: AppStrings.text(TextId.LockedSignIn, this.language()),
          kind: ButtonKind.Primary,
          onTap: () => this.onSignIn()
        })
      }
      .width(180)
      .margin({ top: Dimens.GAP_SM })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL, bottom: 80 })
  }

  @Builder
  menuRow(symbol: Resource, label: string, danger: boolean, action: () => void) {
    Row({ space: Dimens.GAP_MD }) {
      SymbolGlyph(symbol)
        .fontSize(Dimens.FONT_TITLE)
        .fontColor([danger ? this.scheme().danger : this.scheme().textSecondary])
        .width(26)
      Text(label)
        .fontSize(15)
        .fontColor(danger ? this.scheme().danger : this.scheme().textPrimary)
        .layoutWeight(1)
    }
    .width('100%')
    .height(Dimens.SETTING_ROW_HEIGHT)
    .padding({ left: Dimens.GAP_LG, right: Dimens.GAP_LG })
    .onClick(action)
  }

  @Builder
  menuSheet() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.scheme().scrim)
        .onClick(() => this.menuVisible = false)

      Column() {
        Row()
          .width(36)
          .height(4)
          .borderRadius(2)
          .backgroundColor(this.scheme().border)
          .margin({ top: 8, bottom: Dimens.GAP_SM })

        if (this.activeTab === MainTab.Alerts) {
          this.menuRow($r('sys.symbol.checkmark_circle'), AppStrings.text(TextId.MenuMarkAllRead, this.language()),
            false, () => this.markAllRead())
          if (this.canConfigure()) {
            this.menuRow($r('sys.symbol.trash'), AppStrings.text(TextId.MenuSelectDelete, this.language()),
              true, () => this.enterSelectMode())
          }
        } else {
          if (this.canConfigure()) {
            this.menuRow($r('sys.symbol.plus'), AppStrings.text(TextId.MenuAddNest, this.language()),
              false, () => {
                this.menuVisible = false;
                this.onAddNest();
              })
          }
          this.menuRow($r('sys.symbol.magnifyingglass'), AppStrings.text(TextId.MenuSearchNest, this.language()),
            false, () => this.openSearch())
          if (this.canConfigure()) {
            this.menuRow($r('sys.symbol.trash'), AppStrings.text(TextId.MenuSelectDelete, this.language()),
              true, () => this.enterSelectMode())
          }
        }

        Text(AppStrings.text(TextId.MenuCancel, this.language()))
          .width('100%')
          .height(52)
          .textAlign(TextAlign.Center)
          .fontSize(Dimens.FONT_BODY)
          .fontColor(this.scheme().textTertiary)
          .margin({ bottom: Dimens.GAP_SM })
          .onClick(() => this.menuVisible = false)
      }
      .width('100%')
      .padding({ left: Dimens.GAP_SM, right: Dimens.GAP_SM, bottom: this.bottomInset })
      .borderRadius({ topLeft: 24, topRight: 24 })
      .backgroundColor(this.scheme().surface)
      .shadow({ radius: 30, color: this.scheme().shadow, offsetX: 0, offsetY: -6 })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  dockItem(tab: MainTab, label: string, symbol: Resource) {
    Row({ space: 6 }) {
      Stack({ alignContent: Alignment.TopEnd }) {
        SymbolGlyph(symbol)
          .fontSize(Dimens.ICON_MEDIUM)
          .fontColor([this.activeTab === tab ? this.scheme().accent : this.scheme().tabInactive])
        if (tab === MainTab.Alerts && this.unreadAlerts() > 0) {
          Text(this.unreadAlerts() > 99 ? '99+' : this.unreadAlerts().toString())
            .fontSize(8)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .height(Dimens.BADGE_SIZE)
            .constraintSize({ minWidth: Dimens.BADGE_SIZE })
            .padding({ left: 3, right: 3 })
            .borderRadius(Dimens.BADGE_SIZE / 2)
            .textAlign(TextAlign.Center)
            .backgroundColor(this.scheme().statusAlarm)
            .translate({ x: 8, y: -6 })
        }
      }
      .width(Dimens.ICON_MEDIUM)
      .height(Dimens.ICON_MEDIUM)

      if (this.activeTab === tab) {
        Text(label)
          .fontSize(Dimens.FONT_SMALL)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().accent)
      }
    }
    .height(40)
    .padding({ left: 10, right: 10 })
    .borderRadius(20)
    .backgroundColor(this.activeTab === tab ? this.scheme().accentSoft : Color.Transparent)
    .onClick(() => this.switchTab(tab))
  }

  @Builder
  dock() {
    Row({ space: 2 }) {
      this.dockItem(MainTab.Home, AppStrings.text(TextId.TabHome, this.language()), $r('sys.symbol.house'))
      this.dockItem(MainTab.Map, AppStrings.text(TextId.TabMap, this.language()), $r('sys.symbol.map'))
      this.dockItem(MainTab.Alerts, AppStrings.text(TextId.TabAlerts, this.language()), $r('sys.symbol.bell'))
      this.dockItem(MainTab.Profile, AppStrings.text(TextId.TabProfile, this.language()),
        $r('sys.symbol.person_2'))
    }
    .padding({ left: 8, right: 8, top: 6, bottom: 6 })
    .borderRadius(28)
    .backgroundColor(this.scheme().barBackground)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 24, color: this.scheme().shadow, offsetX: 0, offsetY: 8 })
    .margin({ bottom: Dimens.DOCK_BOTTOM_MARGIN + this.bottomInset })
  }

  @Builder
  tabContent() {
    if (this.activeTab === MainTab.Home) {
      HomeTab({
        nests: this.nests,
        alerts: this.alerts,
        selectMode: this.selectMode,
        selectedIds: this.selectedIds,
        searchMode: this.searchMode,
        query: this.query,
        canManage: this.canConfigure(),
        onQueryChange: (value: string) => this.query = value,
        onCloseSearch: () => {
          this.searchMode = false;
          this.query = '';
        },
        onAdd: () => this.onAddNest(),
        onOpen: (nestId: string) => this.onOpenDetail(nestId),
        onToggleSelect: (nestId: string) => this.toggleSelect(nestId),
        onLongPress: (nestId: string) => this.confirmDeleteOne(nestId),
        onSelfCheck: () => this.onSelfCheck(),
        onRefresh: () => this.onRefresh()
      })
    } else if (this.activeTab === MainTab.Map) {
      MapTab({
        nests: this.nests,
        onOpenDetail: (nestId: string) => this.onOpenDetail(nestId),
        onToast: (message: string) => this.onToast(message)
      })
    } else if (this.activeTab === MainTab.Alerts) {
      AlertsTab({
        alerts: this.alerts,
        nests: this.nests,
        selectMode: this.selectMode,
        selectedIds: this.selectedIds,
        onToggleSelect: (alertId: string) => this.toggleSelect(alertId),
        onLongPress: (alertId: string) => this.confirmDeleteOne(alertId),
        onRead: (alertId: string) => this.onReadAlert(alertId),
        onResolve: (alertId: string) => this.onResolveAlert(alertId)
      })
    } else {
      ProfileTab({
        username: this.username,
        displayName: this.displayName,
        role: this.role,
        nests: this.nests,
        alerts: this.alerts,
        notificationsEnabled: this.notificationsEnabled,
        followSystemTheme: this.followSystemTheme,
        signedIn: this.signedIn,
        onSignIn: () => this.onSignIn(),
        onOpenLogs: () => this.onOpenLogs(),
        onOpenUsers: () => this.onOpenUsers(),
        onSignOut: () => this.onSignOut(),
        onNotificationsChange: (enabled: boolean) => this.onNotificationsChange(enabled),
        onThemeChange: (dark: boolean) => this.onThemeChange(dark),
        onFollowSystemChange: (enabled: boolean) => this.onFollowSystemChange(enabled),
        onToggleLanguage: () => this.onToggleLanguage(),
        onAbout: () => this.onAbout(),
        onToast: (message: string) => this.onToast(message)
      })
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        this.header()

        if (!this.signedIn) {
          this.lockedState()
        } else {
          Scroll(this.scroller) {
            Column() {
              this.tabContent()
            }
            .width('100%')
            .padding({
              left: Dimens.PAGE_HORIZONTAL,
              right: Dimens.PAGE_HORIZONTAL,
              bottom: Dimens.CONTENT_BOTTOM_SPACE + this.bottomInset
            })
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
          .align(Alignment.Top)
        }
      }
      .width('100%')
      .height('100%')

      Column() {
        Blank()
        this.dock()
      }
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.Transparent)

      if (this.menuVisible) {
        this.menuSheet()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.scheme().pageBackground)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
