import { AlertRecord } from '../../model/Alert';
import { Nest } from '../../model/Nest';
import { HomeFilter } from '../../viewmodel/NestFilter';
import { UserRole } from '../../model/User';
import { HdsTabs, hdsMaterial } from '@kit.UIDesignKit';
import { Dimens } from '../../theme/Dimens';
import { HdsNavigationMenuItemOptions } from '@kit.UIDesignKit';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { DeviceCapabilities } from '../../common/DeviceCapabilities';
import { AppIconButton } from '../../components/AppIconButton';
import { AppButton, ButtonKind } from '../../components/AppButton';
import { PageScaffold } from '../../components/PageScaffold';
import { HomeTab } from '../home/HomeTab';
import { MapTab } from '../map/MapTab';
import { AlertsTab } from '../alerts/AlertsTab';
import { ProfileTab } from '../profile/ProfileTab';
import { AlertScope } from '../../viewmodel/AlertStats';
import { AppMaterial } from '../../common/AppMaterial';

/** 主界面页签�?*/
enum MainTab {
  Home = 0,
  Map = 1,
  Alerts = 2,
  Profile = 3
}

/** 主界面骨架：固定标题�?+ 内容滚动�?+ 悬浮底栏 + 更多菜单�?*/
@Component
export struct MainShell {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageLink('alertRevision') alertRevision: number = 0;
  @Prop @Watch('onSignedInChanged') signedIn: boolean = false;
  /** 请求回到首页的令牌�?*/
  @Prop @Watch('onHomeRequestChanged') homeRequest: number = 0;
  /** 当前页签变化回调，供页面返回逻辑判断�?*/
  onTabChange: (tab: number) => void = () => {
  };
  @Prop username: string = '';
  @Prop displayName: string = '';
  @Prop avatarUri: string = '';
  @Prop role: UserRole = UserRole.Visitor;
  @Prop nests: Nest[] = [];
  @Prop alerts: AlertRecord[] = [];
  @Prop notificationsEnabled: boolean = true;
  @Prop followSystemTheme: boolean = true;
  /** 最近一次数据同步时间，用于首页运行动态�?*/
  @Prop lastSyncAt: number = 0;
  /** 底部手势区高度，由窗口层统一发布，悬浮底栏与列表末尾留白共用�?*/
  @StorageProp('safeAreaBottom') bottomInset: number = 0;
  /** 设备接入状态文案�?*/
  @Prop linkText: string = 'MQTT 未连接';
  /** 顶部扫码入口�?*/
  onScan: () => void = () => {
  };

  /** 打开设备接入设置�?*/
  onOpenLink: () => void = () => {
  };

  /** 打开本地机巢数据编辑页�?*/
  onEditNestData: () => void = () => {
  };

  onSignIn: () => void = () => {
  };
  /** 打开告警记录页（概览卡片 / 首页最新告警）�?*/
  onOpenAlertRecords: (scope: AlertScope) => void = () => {
  };
  onOpenTimeline: () => void = () => {
  };
  onOpenAlertSettings: () => void = () => {
  };
  onOpenProfileEdit: () => void = () => {
  };
  onOpenAccountSecurity: () => void = () => {
  };
  onAddNest: () => void = () => {
  };
  onOpenDetail: (nestId: string) => void = () => {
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
  /** 打开环境趋势页�?*/
  onOpenEnvTrend: () => void = () => {
  };
  /** 打开「了解更多」警方提示海报�?*/
  onOpenNotice: () => void = () => {
  };
  /** 打开按状态筛选的设备列表�?*/
  onOpenNestList: (filter: HomeFilter) => void = () => {
  };
  /** 打开设备列表（点击添加常用模式）�?*/
  onOpenFavoriteList: () => void = () => {
  };
  /** 地图页常用机巢�?*/
  @Prop favoriteIds: string[] = [];

  @StorageProp('safeAreaTop') safeTop: number = 0;
  @StorageProp('pageHeaderSpace') headerSpace: number = 84;

  @State @Watch('onActiveTabChanged') private activeTab: MainTab = MainTab.Home;
  /** 页签切换方向�? = 从左进入�?1 = 从右进入（都按从上到下顺序）�?*/
  @State private revealDirection: number = 1;
  /** 每次页签切换递增，驱动目标页卡片分段入场�?*/
  @State private revealToken: number = 0;
  /** 本次切换是否播放卡片入场动画：点击底栏为 true，滑动为 false�?*/
  private lastBarClickAt: number = 0;
  private previousTab: MainTab = MainTab.Home;
  @State private refreshing: boolean = false;
  @StorageLink('mainSearchMode') @Watch('onSearchModeChanged') private searchMode: boolean = false;
  @State private query: string = '';
  @State private selectMode: boolean = false;
  @State private selectedIds: string[] = [];

  /** 每个页签独立的滚动控制器，切换页签时只复位目标页签�?*/
  private readonly homeScroller: Scroller = new Scroller();
  private readonly mapScroller: Scroller = new Scroller();
  private readonly alertsScroller: Scroller = new Scroller();
  private readonly profileScroller: Scroller = new Scroller();
  /** 设备是否支持 HDS 悬浮页签 + 系统沉浸材质；不支持时回退普�?Tabs�?*/
  private useFloatingTabs: boolean = false;

  aboutToAppear(): void {
    this.useFloatingTabs = DeviceCapabilities.supportsFloatingTabBar();
  }

  /**
   * 取页签对应的滚动控制器�
   *
   * @param tab 页签
   * @returns 该页签的 Scroller
   */
  private scrollerOf(tab: MainTab): Scroller {
    if (tab === MainTab.Map) {
      return this.mapScroller;
    }
    if (tab === MainTab.Alerts) {
      return this.alertsScroller;
    }
    if (tab === MainTab.Profile) {
      return this.profileScroller;
    }
    return this.homeScroller;
  }

  onSignedInChanged(): void {
    this.activeTab = MainTab.Home;
    this.exitSelect();
    this.searchMode = false;
    this.query = '';
    this.refreshing = false;
    // 登录后页签容器重新挂载，等首帧布局完成再复位滚动位置，避免内容顶到标题�
    setTimeout(() => {
      this.homeScroller.scrollTo({ xOffset: 0, yOffset: 0 });
    }, 500);
  }

  private onActiveTabChanged(): void {
    this.onTabChange(this.activeTab);
  }

  private onSearchModeChanged(): void {
    if (!this.searchMode) {
      this.query = '';
    }
  }

  private onHomeRequestChanged(): void {
    this.goHome();
  }

  private goHome(): void {
    if (this.activeTab !== MainTab.Home) {
      this.revealDirection = 1;
      this.revealToken += 1;
      this.activeTab = MainTab.Home;
      setTimeout(() => {
        this.homeScroller.scrollTo({ xOffset: 0, yOffset: 0 });
      }, 120);
    }
    this.exitSelect();
    this.searchMode = false;
    this.query = '';
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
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
      return '机巢地图';
    }
    if (this.activeTab === MainTab.Alerts) {
      return '告警中心';
    }
    if (this.activeTab === MainTab.Profile) {
      return '我的';
    }
    return '机巢';
  }

  private subtitle(): string {
    if (this.activeTab === MainTab.Profile && !this.signedIn) {
      return '未登录 · 点击登录';
    }
    return '';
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
    this.searchMode = false;
  }

  private exitSelect(): void {
    this.selectMode = false;
    this.selectedIds = [];
  }

  /**
   * 点击页签：立即同步选中态并复位当前页签的列表状态�
   *
   * 只处理底栏点击，避免程序化切换（例如「搜索机巢」跳到首页）时把搜索态清掉�
   *
   * @param index 页签索引
   */
  private onTabBarClick(index: number): void {
    const tab: MainTab = this.tabOfIndex(index);
    if (tab === this.activeTab) {
      // onChange 可能先于 onTabBarClick 触发；这里补一次点击动�
      this.lastBarClickAt = Date.now();
    AppStorage.setOrCreate('revealAnimate', true);
    AppStorage.setOrCreate('instantCharts', false);
    if (this.previousTab !== tab) {
        this.revealDirection = tab > this.previousTab ? -1 : 1;
        this.revealToken += 1;
      }
      return;
    }
    this.lastBarClickAt = Date.now();
    AppStorage.setOrCreate('revealAnimate', true);
    AppStorage.setOrCreate('instantCharts', false);
    this.previousTab = this.activeTab;
    this.revealDirection = tab > this.activeTab ? -1 : 1;
    this.revealToken += 1;
    this.activeTab = tab;
    this.exitSelect();
    this.searchMode = false;
    this.query = '';
    this.refreshing = false;
    this.scrollerOf(tab).scrollTo({ xOffset: 0, yOffset: 0 });
  }

  /**
   * 页签切换完成：同步选中态，保证程序化切换后标题、图标颜色一致�
   *
   * @param index 页签索引
   */
  private onTabIndexChange(index: number): void {
    const reported: MainTab = this.tabOfIndex(index);
    if (reported === this.activeTab) {
      return;
    }
    const byTap: boolean = Date.now() - this.lastBarClickAt < 350;
    this.revealDirection = reported > this.activeTab ? -1 : 1;
    this.previousTab = this.activeTab;
    AppStorage.setOrCreate('revealAnimate', byTap);
    AppStorage.setOrCreate('instantCharts', !byTap);
    this.activeTab = reported;
  }

  /**
   * 索引转页签枚举�
   *
   * @param index 页签索引
   * @returns 页签
   */
  private tabOfIndex(index: number): MainTab {
    if (index === MainTab.Map) {
      return MainTab.Map;
    }
    if (index === MainTab.Alerts) {
      return MainTab.Alerts;
    }
    if (index === MainTab.Profile) {
      return MainTab.Profile;
    }
    return MainTab.Home;
  }

  private confirmDeleteSelected(): void {
    if (this.selectedIds.length === 0) {
      this.onToast('请先选择要删除的条目');
      return;
    }
    const count: string = this.selectedIds.length.toString();
    this.getUIContext().showAlertDialog({
      title: this.activeTab === MainTab.Alerts ? '删除告警' : '删除机巢',
      systemMaterial: AppMaterial.dialog(),
      message: this.activeTab === MainTab.Alerts ?
        '确定删除选中的 ' + count + ' 条告警吗？删除后不可恢复。' :
        '确定删除选中的 ' + count + ' 个机巢吗？删除后不可恢复。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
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
      this.onToast('无权访问多选删除，该功能仅管理员可用');
      return;
    }
    this.getUIContext().showAlertDialog({
      title: this.activeTab === MainTab.Alerts ? '删除告警' : '删除机巢',
      message: this.activeTab === MainTab.Alerts ? '确定删除这条告警吗？' : '确定删除该机巢吗？删除后不可恢复。',
      systemMaterial: AppMaterial.dialog(),
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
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
    this.onMarkAllRead();
  }

  private openSearch(): void {
    this.activeTab = MainTab.Home;
    this.searchMode = true;
  }

  /** 从首页告警卡片直接进入告警记录页�?*/
  private openAlertsTab(): void {
    this.onOpenAlertRecords(AlertScope.All);
  }

  /** 下拉刷新的自定义指示器�?*/
  @Builder
  emptyRefreshHeader() {
    // 必须是可见组件，�?Builder 会让 Refresh 回退到系统默认刷新头，出现第二个刷新效果
    Row()
      .width('100%')
      .height(52)
      .opacity(0)
  }

  private linkColor(): string {
    if (this.linkText.indexOf('已连接') >= 0) {
      return this.scheme().success;
    }
    if (this.linkText.indexOf('连接中') >= 0) {
      return this.scheme().warning;
    }
    if (this.linkText.indexOf('失败') >= 0) {
      return this.scheme().danger;
    }
    return this.scheme().textTertiary;
  }

  private shortLinkText(): string {
    return this.linkText;
  }

  @Builder
  mqttPill() {
    Row({ space: 6 }) {
      Row()
        .width(7)
        .height(7)
        .borderRadius(4)
        .backgroundColor(this.linkColor())
      Text(this.shortLinkText())
        .fontSize(Dimens.FONT_CAPTION)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.scheme().textSecondary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .height(30)
    .padding({ left: 10, right: 12 })
    .borderRadius(Dimens.RADIUS_PILL)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .systemMaterial(AppMaterial.overlay())
    .onClick(() => this.onOpenLink())
  }

  @Builder
  livePill() {
    Row({ space: 6 }) {
      Row()
        .width(7)
        .height(7)
        .borderRadius(4)
        .backgroundColor(this.scheme().statusOnline)
        .shadow({ radius: 6, color: this.scheme().statusOnline, offsetX: 0, offsetY: 0 })
      Text('实时监测')
        .fontSize(Dimens.FONT_CAPTION)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.scheme().textSecondary)
        .maxLines(1)
    }
    .height(30)
    .padding({ left: 10, right: 12 })
    .borderRadius(Dimens.RADIUS_PILL)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .systemMaterial(AppMaterial.overlay())
  }

  @Builder
  moreButton() {
    // 用容器直接承�?bindMenu：按钮自身不�?onClick，否则点击会被按钮吃掉、菜单不�
    Column({ space: 5 }) {
      Row({ space: 5 }) {
        this.menuDot()
        this.menuDot()
      }
      Row({ space: 5 }) {
        this.menuDot()
        this.menuDot()
      }
    }
    .width(Dimens.HEADER_ACTION_SIZE)
    .height(Dimens.HEADER_ACTION_SIZE)
    .justifyContent(FlexAlign.Center)
    .borderRadius(Dimens.HEADER_ACTION_SIZE / 2)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 12, color: this.scheme().shadow, offsetX: 0, offsetY: 4 })
    .systemMaterial(AppMaterial.overlay())
    .bindMenu(this.moreMenu, {
      placement: Placement.BottomRight,
      enableArrow: false,
      offset: { x: 0, y: 6 }
    })
  }
  @Builder
  headerActions() {
    if (this.selectMode) {
      Row({ space: Dimens.GAP_SM }) {
        Text('取消')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textSecondary)
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .borderRadius(Dimens.RADIUS_PILL)
          .backgroundColor(this.scheme().surface)
          .border({ width: 1, color: this.scheme().border })
          .systemMaterial(AppMaterial.overlay())
          .onClick(() => this.exitSelect())
        AppIconButton({
          symbol: $r('sys.symbol.trash'),
          danger: true,
          buttonSize: Dimens.HEADER_ACTION_SIZE,
          iconSize: Dimens.FONT_TITLE,
          onTap: () => this.confirmDeleteSelected()
        })
      }
    } else if (this.signedIn && this.activeTab === MainTab.Home) {
      Row({ space: 8 }) {
        this.mqttPill()
        AppIconButton({
          symbol: $r('sys.symbol.barcode_viewfinder'),
          buttonSize: Dimens.HEADER_ACTION_SIZE,
          iconSize: Dimens.FONT_TITLE,
          opaque: true,
          onTap: () => this.onScan()
        })
        this.moreButton()
      }
    } else if (this.signedIn && this.activeTab === MainTab.Alerts) {
      Row({ space: 8 }) {
        this.livePill()
        this.moreButton()
      }
    } else if (this.activeTab === MainTab.Map) {
      AppIconButton({
        symbol: $r('sys.symbol.arrow_clockwise'),
        buttonSize: Dimens.HEADER_ACTION_SIZE,
        iconSize: Dimens.FONT_TITLE,
        opaque: true,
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
      top: 8, bottom: Dimens.GAP_SM })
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

      Text('登录后查看机巢数据')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.scheme().textPrimary)

      Column() {
        AppButton({
          label: '立即登录',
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

  /** 「更多」按钮上的一个圆点（四点�?2×2 排布，与系统更多图标一致）�?*/
  @Builder
  menuDot() {
    Row()
      .width(5)
      .height(5)
      .borderRadius(2.5)
      .backgroundColor(this.scheme().textSecondary)
  }

  /** 右上角「更多」：系统样式下拉菜单，菜单项随当前页签变化�?*/
  @Builder
  moreMenu() {
    Menu() {
      if (this.activeTab === MainTab.Alerts) {
        MenuItem({ content: '全部标记已读' })
          .onClick(() => this.markAllRead())
        MenuItem({ content: '告警记录' })
          .onClick(() => this.onOpenAlertRecords(AlertScope.All))
      } else if (this.activeTab === MainTab.Home) {
        // 首页只保留巡检与刷新；添加 / 搜索 / 多选删除不再从首页更多菜单进入
        MenuItem({ content: '一键自检' })
          .onClick(() => this.onSelfCheck())
        MenuItem({ content: '刷新状态' })
          .onClick(() => this.onRefresh())
      }
    }
    .backgroundColor(this.scheme().surfaceElevated)
    .fontColor(this.scheme().textPrimary)
    .systemMaterial(AppMaterial.panel())
  }

  /**
   * 单个页签：图�?+ 选中态文�?+ 告警角标�
   *
   * 只画内容，不画底栏底色与模糊；底栏材质由 HdsTabs 的系统沉浸光感材质负责，
   * 降级 Tabs 时由普�?TabBar 自己处理�
   *
   * @param tab 页签
   * @param label 文案
   * @param symbol 图标
   */
  @Builder
  tabItem(tab: MainTab, label: string, symbol: Resource) {
    Row() {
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
      .backgroundColor(this.activeTab === tab ? this.scheme().tabSelected : Color.Transparent)
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
  }

  /**
   * 单个页签内容：下拉刷�?+ 滚动视口�
   *
   * 滚动视口覆盖整个页签高度（含悬浮底栏所在区域），底部留白放在内容末尾，
   * 让最后一项能完整滚到悬浮底栏上方�
   *
   * @param tab 页签
   */
  @Builder
  tabPage(tab: MainTab) {
    Stack({ alignContent: Alignment.Top }) {
      Refresh({ refreshing: $$this.refreshing, builder: this.emptyRefreshHeader }) {
        Scroll(this.scrollerOf(tab)) {
          Column() {
            this.tabBody(tab)
          }
          .width('100%')
          .padding({
            left: Dimens.PAGE_HORIZONTAL,
            right: Dimens.PAGE_HORIZONTAL,
            // 首屏留白放在滚动内容里，让内容滚到标题栏下方，保�?HDS 渐变模糊
            top: this.headerSpace + Dimens.HEADER_CONTENT_GAP,
            // 沉浸滚动：内容从底栏与手势区背后经过，末尾留出底栏高�
            bottom: Dimens.CONTENT_BOTTOM_SPACE + this.bottomInset
          })
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .friction(Dimens.SCROLL_FRICTION)
        .flingSpeedLimit(Dimens.FLING_SPEED_LIMIT)
        .align(Alignment.Top)
      }
      .width('100%')
      .height('100%')
      .onRefreshing(() => {
        this.refreshing = true;
        this.onRefresh();
        // 数据是本地同步的，保留一小段指示器时间让「正在刷新」可被感�
        setTimeout(() => {
          this.refreshing = false;
        }, 1400);
      })

      // 原生刷新头在标题栏下方会�?HDS 标题栏遮挡，这里用悬浮指示器显示刷新状�
      if (this.refreshing) {
        Row({ space: 8 }) {
          LoadingProgress()
            .width(18)
            .height(18)
            .color(this.scheme().accent)
          Text('正在同步数据…')
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.scheme().textTertiary)
        }
        .width('100%')
        .height(44)
        .justifyContent(FlexAlign.Center)
        .position({ x: 0, y: this.headerSpace + Dimens.HEADER_CONTENT_GAP })
        .zIndex(20)
        .hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%')
    .height('100%')
  }

  /** 四个页签，HdsTabs 与降�?Tabs 共用同一份页签与内容定义�?*/
  @Builder
  tabPages() {
    TabContent() {
      this.tabPage(MainTab.Home)
    }
    .tabBar(this.tabItem(MainTab.Home, '首页', $r('sys.symbol.house')))

    TabContent() {
      this.tabPage(MainTab.Map)
    }
    .tabBar(this.tabItem(MainTab.Map, '地图', $r('sys.symbol.map')))

    TabContent() {
      this.tabPage(MainTab.Alerts)
    }
    .tabBar(this.tabItem(MainTab.Alerts, '告警', $r('sys.symbol.bell')))

    TabContent() {
      this.tabPage(MainTab.Profile)
    }
    .tabBar(this.tabItem(MainTab.Profile, '我的', $r('sys.symbol.person_2')))
  }

  /**
   * HDS 悬浮底栏�
   *
   * 开�?barOverlap 让底栏叠在内容上；barFloatingStyle 只配置底部间距与系统沉浸光感材质�
   * 不再设置 barBackgroundColor / barBackgroundBlurStyle / barBackgroundStyle�?   * 避免自绘底色或模糊盖住系统材质�?   */
  @Builder
  floatingTabs() {
    HdsTabs({ index: this.activeTab, barPosition: BarPosition.End }) {
      this.tabPages()
    }
    .vertical(false)
    .barOverlap(true)
    .scrollable(true)
    .animationDuration(260)
    .barFloatingStyle({
      barBottomMargin: Dimens.DOCK_BOTTOM_MARGIN + this.bottomInset,
      systemMaterialEffect: {
        materialType: hdsMaterial.MaterialType.IMMERSIVE,
        materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
      }
    })
    .width('100%')
    .height('100%')
    .onChange((index: number) => this.onTabIndexChange(index))
    .onTabBarClick((index: number) => this.onTabBarClick(index))
  }

  /**
   * 普�?Tabs 降级�
   *
   * 设备不支�?HDS 悬浮页签或系统沉浸材质时使用，页签、图标、选中态与路由行为保持一致�
   */
  @Builder
  fallbackTabs() {
    Tabs({ index: this.activeTab, barPosition: BarPosition.End }) {
      this.tabPages()
    }
    .vertical(false)
    .barOverlap(true)
    .scrollable(true)
    .animationDuration(260)
    .barBackgroundColor(this.scheme().barBackground)
    .barBackgroundBlurStyle(BlurStyle.COMPONENT_THICK)
    .width('100%')
    .height('100%')
    .onChange((index: number) => this.onTabIndexChange(index))
    .onTabBarClick((index: number) => this.onTabBarClick(index))
  }

  /** 页面主体：未登录时的锁定态，或带悬浮底栏的页签容器�?*/
  @Builder
  body() {
    if (!this.signedIn) {
      this.lockedState()
    } else if (this.useFloatingTabs) {
      this.floatingTabs()
    } else {
      this.fallbackTabs()
    }
  }

  @Builder
  tabBody(tab: MainTab) {
    if (tab === MainTab.Home) {
      HomeTab({
        nests: this.nests,
        alerts: this.alerts,
        selectMode: this.selectMode,
        selectedIds: this.selectedIds,
        searchMode: this.searchMode,
        query: this.query,
        canManage: this.canConfigure(),
        lastSyncAt: this.lastSyncAt,
        active: this.activeTab === MainTab.Home,
        revealToken: this.revealToken,
        revealDirection: this.revealDirection,
        onQueryChange: (value: string) => this.query = value,
        onCloseSearch: () => {
          this.searchMode = false;
          this.query = '';
        },
        onAdd: () => this.onAddNest(),
        onOpen: (nestId: string) => this.onOpenDetail(nestId),
        onToggleSelect: (nestId: string) => this.toggleSelect(nestId),
        onLongPress: (nestId: string) => this.confirmDeleteOne(nestId),
        onOpenAlerts: () => this.openAlertsTab(),
        onOpenLogs: () => this.onOpenLogs(),
        onOpenTrend: () => this.onOpenEnvTrend(),
        onOpenNotice: () => this.onOpenNotice(),
        onOpenStatFilter: (filter: HomeFilter) => this.onOpenNestList(filter)
      })
    } else if (tab === MainTab.Map) {
      MapTab({
        nests: this.nests,
        favoriteIds: this.favoriteIds,
        active: this.activeTab === MainTab.Map,
        revealToken: this.revealToken,
        revealDirection: this.revealDirection,
        onOpenDetail: (nestId: string) => this.onOpenDetail(nestId),
        onToast: (message: string) => this.onToast(message),
        onOpenNestList: () => this.onOpenNestList(HomeFilter.All),
        onAddFavorite: () => this.onOpenFavoriteList()
      })
    } else if (tab === MainTab.Alerts) {
      // 用版本号作为 key，告警变化时强制重建概览页，避免 HDS 缓存导致四张统计卡不刷新
      ForEach([this.alertRevision], (revision: number) => {
        AlertsTab({
          active: this.activeTab === MainTab.Alerts,
          revealToken: this.revealToken,
          revealDirection: this.revealDirection,
          onOpenRecords: (scope: AlertScope) => this.onOpenAlertRecords(scope),
          onOpenTimeline: () => this.onOpenTimeline()
        })
      }, (revision: number) => revision.toString())
    } else {
      ProfileTab({
        username: this.username,
        displayName: this.displayName,
        avatarUri: this.avatarUri,
        role: this.role,
        nests: this.nests,
        alerts: this.alerts,
        notificationsEnabled: this.notificationsEnabled,
        followSystemTheme: this.followSystemTheme,
        signedIn: this.signedIn,
        active: this.activeTab === MainTab.Profile,
        revealToken: this.revealToken,
        revealDirection: this.revealDirection,
        onSignIn: () => this.onSignIn(),
        onOpenLogs: () => this.onOpenLogs(),
        onOpenUsers: () => this.onOpenUsers(),
        onSignOut: () => this.onSignOut(),
        onNotificationsChange: (enabled: boolean) => this.onNotificationsChange(enabled),
        onThemeChange: (dark: boolean) => this.onThemeChange(dark),
        onFollowSystemChange: (enabled: boolean) => this.onFollowSystemChange(enabled),
        onAbout: () => this.onAbout(),
        onToast: (message: string) => this.onToast(message),
        onOpenAlertSettings: () => this.onOpenAlertSettings(),
        onOpenProfileEdit: () => this.onOpenProfileEdit(),
        onOpenAccountSecurity: () => this.onOpenAccountSecurity(),
        linkText: this.linkText,
        onOpenLink: () => this.onOpenLink(),
        onEditNestData: () => this.onEditNestData()
      })
    }
  }

  private navMenus(): HdsNavigationMenuItemOptions[] {
    const items: HdsNavigationMenuItemOptions[] = [];
    if (this.selectMode) {
      items.push({
        content: {
          icon: $r('sys.symbol.trash'),
          action: () => this.confirmDeleteSelected()
        }
      });
      items.push({
        content: {
          icon: $r('sys.symbol.xmark'),
          action: () => this.exitSelect()
        }
      });
      return items;
    }
    if (this.activeTab === MainTab.Map) {
      items.push({
        content: {
          icon: $r('sys.symbol.arrow_clockwise'),
          action: () => this.onRefresh()
        }
      });
      return items;
    }
    if (this.activeTab === MainTab.Alerts) {
      items.push({
        content: {
          icon: $r('sys.symbol.checkmark'),
          action: () => this.markAllRead()
        }
      });
      items.push({
        content: {
          icon: $r('sys.symbol.list_bullet'),
          action: () => this.onOpenAlertRecords(AlertScope.All)
        }
      });
      return items;
    }
    if (this.canConfigure()) {
      items.push({
        content: {
          icon: $r('sys.symbol.plus'),
          action: () => this.onAddNest()
        }
      });
    }
    items.push({
      content: {
        icon: $r('sys.symbol.magnifyingglass'),
        action: () => this.openSearch()
      }
    });
    if (this.canConfigure()) {
      items.push({
        content: {
          icon: $r('sys.symbol.trash'),
          action: () => this.enterSelectMode()
        }
      });
    }
    return items;
  }
  @Builder
  headerOverlay() {
    Row() {
      this.headerActions()
    }
    .width('100%')
    .height(56)
    .justifyContent(FlexAlign.End)
    .alignItems(VerticalAlign.Center)
    .padding({ right: Dimens.PAGE_HORIZONTAL })
  }

  build() {
    PageScaffold({
      scrollable: false,
      // 页签内容自行延伸到手势区背后，底部留白由每个 Scroll 的内容末尾处�
      reserveBottom: false,
      headerSpaceKey: 'pageHeaderSpace',
      pageScrollers: [this.homeScroller, this.mapScroller, this.alertsScroller, this.profileScroller],
      pageTitle: this.title(),
      pageSubtitle: this.subtitle(),
      hasHeaderOverlay: true,
      headerOverlay: this.headerOverlay.bind(this),
      content: this.body.bind(this)
    })
  }
}

