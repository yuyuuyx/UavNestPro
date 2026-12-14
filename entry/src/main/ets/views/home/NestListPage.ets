import { Nest, NestStatus } from '../../model/Nest';
import { countByStatus, filterNests, HomeFilter } from '../../viewmodel/NestFilter';
import { Dimens } from '../../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { AppMaterial } from '../../common/AppMaterial';
import { AppIconButton } from '../../components/AppIconButton';
import { EmptyState } from '../../components/EmptyState';
import { FilterChip } from '../../components/FilterChip';
import { NearbyNestCard } from '../../components/NearbyNestCard';
import { PageScaffold } from '../../components/PageScaffold';
import { SearchField } from '../../components/SearchField';

/** 设备列表页：从首页统计卡进入，按对应状态过滤设备。 */
@Component
export struct NestListPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop nests: Nest[] = [];
  @Prop initialFilter: HomeFilter = HomeFilter.All;
  /** 点击添加常用模式：点击卡片即切换常用，不再进入详情。 */
  @Prop pickMode: boolean = false;
  @Prop favoriteIds: string[] = [];
  onBack: () => void = () => {
  };
  onOpen: (nestId: string) => void = () => {
  };
  onToggleFavorite: (nestId: string) => void = () => {
  };
  onSelfCheck: () => void = () => {
  };
  onRefresh: () => void = () => {
  };
  onAddNest: () => void = () => {
  };
  onDeleteNests: (nestIds: string[]) => void = () => {
  };

  @State private filter: HomeFilter = HomeFilter.All;
  @State private query: string = '';
  @State private searchVisible: boolean = false;
  @State private selectMode: boolean = false;
  @State private selectedIds: string[] = [];
  /** 搜索框是否打开，供页面返回键判断优先级。 */
  @StorageLink('subSearchOpen') private subSearchOpen: boolean = false;
  @StorageLink('subSearchCloseTick') @Watch('onSearchCloseTick') private searchCloseTick: number = 0;

  aboutToAppear(): void {
    this.filter = this.initialFilter;
  }

  aboutToDisappear(): void {
    this.subSearchOpen = false;
  }

  private onSearchCloseTick(): void {
    if (this.subSearchOpen) {
      this.searchVisible = false;
      this.query = '';
      this.subSearchOpen = false;
    }
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private visibleNests(): Nest[] {
    return filterNests(this.nests, this.filter, this.query);
  }

  private filterLabel(): string {
    if (this.filter === HomeFilter.Online) {
      return '在线运行';
    }
    if (this.filter === HomeFilter.Alarm) {
      return '告警设备';
    }
    if (this.filter === HomeFilter.Charging) {
      return '充电设备';
    }
    if (this.filter === HomeFilter.Offline) {
      return '离线设备';
    }
    return '全部设备';
  }

  private emptyText(): string {
    if (this.query.trim().length > 0) {
      return '没有找到匹配的设备';
    }
    if (this.filter === HomeFilter.Online) {
      return '暂无在线设备';
    }
    if (this.filter === HomeFilter.Alarm) {
      return '暂无告警设备';
    }
    if (this.filter === HomeFilter.Charging) {
      return '暂无充电设备';
    }
    if (this.filter === HomeFilter.Offline) {
      return '暂无离线设备';
    }
    return '暂无设备';
  }

  private enterSelectMode(): void {
    this.searchVisible = false;
    this.subSearchOpen = false;
    this.query = '';
    this.selectedIds = [];
    this.selectMode = true;
  }

  private exitSelectMode(): void {
    this.selectMode = false;
    this.selectedIds = [];
  }

  private isSelected(nestId: string): boolean {
    return this.selectedIds.includes(nestId);
  }

  private toggleSelected(nestId: string): void {
    if (this.isSelected(nestId)) {
      this.selectedIds = this.selectedIds.filter((id: string) => id !== nestId);
    } else {
      this.selectedIds = this.selectedIds.concat([nestId]);
    }
  }

  private confirmDelete(): void {
    if (this.selectedIds.length === 0) {
      return;
    }
    const count: string = this.selectedIds.length.toString();
    this.getUIContext().showAlertDialog({
      systemMaterial: AppMaterial.dialog(),
      title: '删除机巢',
      message: '确定删除选中的 ' + count + ' 个机巢吗？删除后不可恢复。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        fontColor: this.scheme().danger,
        action: () => {
          this.onDeleteNests(this.selectedIds);
          this.exitSelectMode();
        }
      }
    });
  }

  @Builder
  private menuDot() {
    Row()
      .width(5)
      .height(5)
      .borderRadius(2.5)
      .backgroundColor(this.scheme().textSecondary)
  }

  /** 右上角「更多」：与首页一致的一键自检 / 刷新状态。 */
  @Builder
  private moreMenu() {
    Menu() {
      if (!this.pickMode) {
        MenuItem({ content: '添加机巢' })
          .onClick(() => this.onAddNest())
        MenuItem({ content: '多选' })
          .onClick(() => this.enterSelectMode())
      }
      MenuItem({ content: '一键自检' })
        .onClick(() => this.onSelfCheck())
      MenuItem({ content: '刷新状态' })
        .onClick(() => this.onRefresh())
    }
    .backgroundColor(this.scheme().surfaceElevated)
    .fontColor(this.scheme().textPrimary)
    .systemMaterial(AppMaterial.panel())
  }

  @Builder
  private moreButton() {
    // 容器直接承载 bindMenu，按钮自身不接 onClick，避免点击被按钮吃掉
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

  /** 标题栏右上角：搜索与更多并排。 */
  @LocalBuilder
  private headerOverlay() {
    Row({ space: Dimens.GAP_SM }) {
      if (this.selectMode) {
        AppIconButton({
          symbol: $r('sys.symbol.xmark'),
          buttonSize: Dimens.HEADER_ACTION_SIZE,
          iconSize: Dimens.FONT_TITLE,
          opaque: true,
          onTap: () => this.exitSelectMode()
        })
        AppIconButton({
          symbol: $r('sys.symbol.trash'),
          danger: true,
          buttonSize: Dimens.HEADER_ACTION_SIZE,
          iconSize: Dimens.FONT_TITLE,
          opaque: true,
          onTap: () => this.confirmDelete()
        })
      } else {
        AppIconButton({
          symbol: $r('sys.symbol.magnifyingglass'),
          buttonSize: Dimens.HEADER_ACTION_SIZE,
          iconSize: Dimens.FONT_TITLE,
          opaque: true,
          onTap: () => {
            this.searchVisible = !this.searchVisible;
            if (!this.searchVisible) {
              this.query = '';
            }
            this.subSearchOpen = this.searchVisible;
          }
        })
        this.moreButton()
      }
    }
    .width('100%')
    .height(56)
    .justifyContent(FlexAlign.End)
    .alignItems(VerticalAlign.Center)
    .padding({ right: Dimens.PAGE_HORIZONTAL })
  }

  @LocalBuilder
  private pageContent() {
    Column({ space: Dimens.GAP_MD }) {
      if (this.searchVisible && !this.selectMode) {
        SearchField({
          value: this.query,
          placeholder: '搜索名称 / 设备编码 / 地址',
          autoFocus: true,
          onValueChange: (value: string) => this.query = value
        })
      }

      Row({ space: 18 }) {
        FilterChip({
          label: '全部',
          count: this.nests.length,
          active: this.filter === HomeFilter.All,
          onTap: () => this.filter = HomeFilter.All
        })
        FilterChip({
          label: '在线',
          count: countByStatus(this.nests, NestStatus.Online),
          active: this.filter === HomeFilter.Online,
          onTap: () => this.filter = HomeFilter.Online
        })
        FilterChip({
          label: '告警',
          count: countByStatus(this.nests, NestStatus.Alarm),
          active: this.filter === HomeFilter.Alarm,
          onTap: () => this.filter = HomeFilter.Alarm
        })
        FilterChip({
          label: '充电',
          count: countByStatus(this.nests, NestStatus.Charging),
          active: this.filter === HomeFilter.Charging,
          onTap: () => this.filter = HomeFilter.Charging
        })
        FilterChip({
          label: '离线',
          count: countByStatus(this.nests, NestStatus.Offline),
          active: this.filter === HomeFilter.Offline,
          onTap: () => this.filter = HomeFilter.Offline
        })
      }
      .width('100%')

      Text(this.selectMode ? '点击卡片选择，右上角删除' :
        (this.pickMode ? '点击机巢即可加入 / 移出常用' : '长按机巢可加入 / 移出常用'))
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: -2 })

      if (this.visibleNests().length === 0) {
        EmptyState({
          message: this.emptyText(),
          symbol: $r('sys.symbol.house')
        })
      } else {
        Column({ space: 10 }) {
          ForEach(this.visibleNests(), (nest: Nest) => {
            Stack({ alignContent: Alignment.TopStart }) {
              NearbyNestCard({
                nest: nest,
                onOpen: () => {
                  if (this.selectMode) {
                    this.toggleSelected(nest.id);
                  } else if (this.pickMode) {
                    this.onToggleFavorite(nest.id);
                  } else {
                    this.onOpen(nest.id);
                  }
                }
              })

              if (this.selectMode) {
                Stack({ alignContent: Alignment.Center }) {
                  if (this.isSelected(nest.id)) {
                    SymbolGlyph($r('sys.symbol.checkmark'))
                      .fontSize(12)
                      .fontColor([Color.White])
                  }
                }
                .width(22)
                .height(22)
                .borderRadius(11)
                .backgroundColor(this.isSelected(nest.id) ? this.scheme().accent : this.scheme().surface)
                .border({
                  width: 1,
                  color: this.isSelected(nest.id) ? this.scheme().accent : this.scheme().border
                })
                .margin({ left: 10, top: 10 })
                .hitTestBehavior(HitTestMode.None)
              }
            }
            .width('100%')
            .borderRadius(18)
            .border({
              width: this.selectMode && this.isSelected(nest.id) ? 2 : 0,
              color: this.scheme().accent
            })
            .gesture(LongPressGesture({ repeat: false, duration: 500 })
              .onAction(() => {
                if (!this.selectMode) {
                  this.onToggleFavorite(nest.id);
                }
              }))
          }, (nest: Nest) => nest.id)
        }
        .width('100%')
      }

      Text(this.selectMode ? '已选 ' + this.selectedIds.length.toString() + ' 台' :
        (this.pickMode ? '点击机巢切换常用，返回后地图页生效' : '点击卡片查看设备详情'))
        .width('100%')
        .textAlign(TextAlign.Center)
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: Dimens.GAP_SM })
    }
    .width('100%')
    .padding({ left: Dimens.PAGE_HORIZONTAL, right: Dimens.PAGE_HORIZONTAL, top: Dimens.GAP_MD })
  }

  build() {
    PageScaffold({
      pageTitle: this.pickMode ? '选择常用机巢' : '设备列表',
      pageSubtitle: this.selectMode ? '已选 ' + this.selectedIds.length.toString() + ' 台' :
        (this.pickMode ? '已选 ' + this.favoriteIds.length.toString() + ' 个 · 点击切换' :
          (this.filterLabel() + ' · ' + this.visibleNests().length.toString() + ' 台')),
      showBack: true,
      onBack: () => this.onBack(),
      hasHeaderOverlay: true,
      headerOverlay: () => {
        this.headerOverlay();
      },
      contentBottomSpace: 24,
      content: () => {
        this.pageContent();
      }
    })
  }
}