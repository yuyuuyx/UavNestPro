
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';
import {
  BlurStrategy,
  hdsMaterial,
  HdsNavigation,
  HdsNavigationMenuItemOptions,
  HdsNavigationTitleMode,
  ScrollEffectType
} from '@kit.UIDesignKit';
import { LengthMetrics } from '@kit.ArkUI';

/** HDS MINI 标题栏高度（vp），不含系统状态栏。 */
const HDS_MINI_TITLE_BAR_HEIGHT: number = 56;

/**
/**
 * 公共页面容器（HDS 原生标题栏）。
 *
 * - 标题、副标题、返回按钮由 HDS 绘制；
 * - 滚动时由 `titleBar.style.scrollEffectOpts = GRADIENT_BLUR` 提供渐变模糊；
 * - `bindToScrollable` 绑定页面真实使用的 Scroller；
 * - 内容铺满整页，标题栏悬浮在内容之上，首屏留白放在滚动内容内部；
 * - 顶部安全区统一按 `safeTop + HDS MINI 56vp` 计算一次。
 *
 * 用法：
 * ```ts
 * PageScaffold({
 *   pageTitle: '后台日志',
 *   pageSubtitle: '共 25 条记录',
 *   showBack: true,
 *   onBack: () => this.onBack(),
 *   content: this.pageBody.bind(this)
 * })
 * ```
 */
@Component
export struct PageScaffold {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('safeAreaTop') @Watch('syncHeaderSpace') safeTop: number = 0;
  @StorageProp('safeAreaBottom') safeBottom: number = 0;
  @StorageProp('safeAreaLeft') safeLeft: number = 0;
  @StorageProp('safeAreaRight') safeRight: number = 0;

  /** 顶部安全区总高度：状态栏 + HDS MINI 标题栏 56vp。 */
  @State private headerSpace: number = 0;
  /** 首屏内容入场动画状态。 */
  @State private entered: boolean = false;
  /** 发布顶部高度的 AppStorage 键，供自建 List / Scroll 页面读取。 */
  @Prop headerSpaceKey: string = '';

  /** 页面标题。 */
  @Prop pageTitle: string = '';
  /** 页面副标题，为空时不显示。 */
  @Prop pageSubtitle: string = '';
  /** 是否显示返回按钮。 */
  @Prop showBack: boolean = false;
  /** 特殊页面覆盖顶部高度（vp）；> 0 生效，<= 0 使用自动计算。 */
  @Prop contentTopInset: number = -1;
  /** 返回回调。 */
  onBack: () => void = () => {
  };
  /** HDS 原生菜单项。 */
  @Prop menuItems: HdsNavigationMenuItemOptions[] = [];
  /** 是否在标题栏内叠加自定义操作区。 */
  @Prop hasHeaderOverlay: boolean = false;

  /** 是否由容器创建滚动视图。 */
  @Prop scrollable: boolean = true;
  /** 自建 List / Scroll 的 Scroller，供 HDS 标题栏绑定滚动效果。 */
  @Prop pageScrollers: Scroller[] = [];
  /** 滚动内容末尾额外留白。 */
  @Prop contentBottomSpace: number = 0;
  /** 是否渲染底部固定区。 */
  @Prop hasFooter: boolean = false;
  /** 是否在底部预留手势区。 */
  @Prop reserveBottom: boolean = true;
  /** 页面底色。 */
  @Prop pageBackground: string = '';

  /** 滚动开始回调。 */
  onScrollStart: () => void = () => {
  };
  /** 滚动结束回调。 */
  onScrollStop: () => void = () => {
  };

  @Builder
  emptyBuilder() {
  }

  /** 页面主体。 */
  @BuilderParam content: () => void = this.emptyBuilder;
  /** 底部固定区。 */
  @BuilderParam footer: () => void = this.emptyBuilder;
  /** 覆盖层（弹窗、遮罩等）。 */
  @BuilderParam overlayContent: () => void = this.emptyBuilder;
  /** 标题栏右侧自定义操作区。 */
  @BuilderParam headerOverlay: () => void = this.emptyBuilder;

  private readonly scroll: Scroller = new Scroller();

  aboutToAppear(): void {
    this.syncHeaderSpace();
    setTimeout(() => {
      this.getUIContext().animateTo({ duration: 300, curve: Curve.FastOutSlowIn }, () => {
        this.entered = true;
      });
    }, 0);
  }

  /** 唯一的顶部高度计算点：系统状态栏 + HDS MINI 标题栏。 */
  private syncHeaderSpace(): void {
    const autoInset: number = this.safeTop + HDS_MINI_TITLE_BAR_HEIGHT;
    const inset: number = this.contentTopInset > 0 ? this.contentTopInset : autoInset;
    this.headerSpace = inset;
    if (this.headerSpaceKey.length > 0) {
      AppStorage.setOrCreate<number>(this.headerSpaceKey, inset);
    }
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private pageColor(): string {
    return this.pageBackground.length > 0 ? this.pageBackground : this.scheme().pageBackground;
  }

  private bottomPadding(): number {
    return this.reserveBottom ? this.safeBottom : 0;
  }

  private contentBottomPadding(): number {
    return this.hasFooter ? 0 : this.bottomPadding();
  }

  private headerContentGap(): number {
    return Dimens.HEADER_CONTENT_GAP;
  }

  private scrollers(): Scroller[] {
    return this.scrollable ? [this.scroll] : this.pageScrollers;
  }

  build() {
    HdsNavigation() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          Stack({ alignContent: Alignment.TopStart }) {
            if (this.scrollable) {
              Scroll(this.scroll) {
                Column() {
                  this.content()
                }
                .width('100%')
                .padding({
                  top: this.headerSpace + this.headerContentGap(),
                  bottom: this.contentBottomPadding() + this.contentBottomSpace
                })
                .opacity(this.entered ? 1 : 0)
                .translate({ y: this.entered ? 0 : 10 })
              }
              .width('100%')
              .height('100%')
              .scrollBar(BarState.Off)
              .edgeEffect(EdgeEffect.Spring)
              .friction(Dimens.SCROLL_FRICTION)
              .flingSpeedLimit(Dimens.FLING_SPEED_LIMIT)
              .align(Alignment.Top)
              .onScrollStart(() => this.onScrollStart())
              .onScrollStop(() => this.onScrollStop())
            } else {
              Column() {
                this.content()
              }
              .width('100%')
              .height('100%')
              .padding({ bottom: this.contentBottomPadding() })
              .opacity(this.entered ? 1 : 0)
              .translate({ y: this.entered ? 0 : 10 })
            }
          }
          .width('100%')
          .layoutWeight(1)

          if (this.hasFooter) {
            Column() {
              this.footer()
            }
            .width('100%')
            .padding({ bottom: this.bottomPadding() })
            .backgroundColor(this.pageColor())
          }
        }
        .width('100%')
        .height('100%')
        .padding({ left: this.safeLeft, right: this.safeRight })

        this.overlayContent()
      }
      .width('100%')
      .height('100%')
      .clip(false)
    }
    .titleBar({
      content: {
        title: {
          mainTitle: this.pageTitle,
          subTitle: this.pageSubtitle.length > 0 ? this.pageSubtitle : undefined
        },
        backIcon: this.showBack ? {
          action: () => this.onBack()
        } : undefined,
        menu: this.menuItems.length > 0 ? {
          value: this.menuItems
        } : undefined,
        stackBuilder: this.hasHeaderOverlay ? this.headerOverlay.bind(this) : undefined
      },
      padding: {
        start: LengthMetrics.vp(Dimens.PAGE_HORIZONTAL),
        end: LengthMetrics.vp(Dimens.PAGE_HORIZONTAL)
      },
      style: {
        // 顶部常驻模糊：HDS 沉浸渐变模糊 + 沉浸材质，滚动/松手后都保持磨砂效果
        blurStrategy: BlurStrategy.ENABLE,
        scrollEffectOpts: {
          enableScrollEffect: true,
          scrollEffectType: ScrollEffectType.IMMERSIVE_GRADIENT_BLUR,
          blurEffectiveStartOffset: LengthMetrics.vp(0),
          blurEffectiveEndOffset: LengthMetrics.vp(56)
        },
        systemMaterialEffect: {
          materialType: hdsMaterial.MaterialType.IMMERSIVE,
          materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
        },
        originalStyle: {
          backgroundStyle: {
            backgroundColor: Color.Transparent,
            blurRadius: 24,
            maskExtraHeight: 24
          },
          contentStyle: {
            titleStyle: {
              mainTitleColor: $r('sys.color.font_primary'),
              subTitleColor: $r('sys.color.font_secondary')
            },
            backIconStyle: {
              iconColor: $r('sys.color.font_primary'),
              backgroundColor: this.scheme().surfaceElevated
            },
            menuStyle: {
              iconColor: $r('sys.color.font_primary')
            }
          }
        },
        scrollEffectStyle: {
          backgroundStyle: {
            backgroundColor: Color.Transparent,
            blurRadius: 32,
            maskExtraHeight: 24
          },
          contentStyle: {
            titleStyle: {
              mainTitleColor: $r('sys.color.font_primary'),
              subTitleColor: $r('sys.color.font_secondary')
            },
            backIconStyle: {
              iconColor: $r('sys.color.font_primary'),
              backgroundColor: this.scheme().surfaceElevated
            },
            menuStyle: {
              iconColor: $r('sys.color.font_primary')
            }
          }
        }
      },
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: true
    })
    .mode(NavigationMode.Stack)
    .titleMode(HdsNavigationTitleMode.MINI)
    .hideBackButton(!this.showBack)
    .bindToScrollable(this.scrollers())
    .width('100%')
    .height('100%')
    .backgroundColor(this.pageColor())
  }
}