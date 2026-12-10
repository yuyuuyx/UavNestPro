import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';
import {
  HdsNavigation,
  HdsNavigationMenuItemOptions,
  HdsNavigationTitleMode,
  ScrollEffectType
} from '@kit.UIDesignKit';
import { LengthMetrics } from '@kit.ArkUI';

/** HDS MINI 标题栏高度（vp），不含系统状态栏。 */
const HDS_MINI_TITLE_BAR_HEIGHT: number = 56;

/**
 * 閸忣剙鍙℃い鐢告桨鐎圭懓娅掗敍鍦欴S 閸樼喓鏁撻弽鍥暯閺嶅骏绱氶妴? *
 * 娴ｈ法鏁?HdsNavigation 閻ㄥ嫬甯悽?titleBar閿? * - 閺嶅洭顣介妴浣稿閺嶅洭顣介妴浣界箲閸ョ偞瀵滈柦顔衡偓浣藉綅閸楁洜鏁?HDS 缂佹ê鍩楅敍灞剧泊閸斻劍妞傞悽鍗炲斧閻? *   `titleBar.style.scrollEffectOpts = GRADIENT_BLUR` 閹绘劒绶靛〒鎰綁濡紕纭﹂敍? * - `bindToScrollable` 缂佹垵鐣炬い鐢告桨閻喎鐤勬担璺ㄦ暏閻?Scroller閿涘牆顔愰崳銊ュ敶缂冾喗鍨ㄦい鐢告桨閼奉亜缂撻敍澶涚幢
 * - 閸愬懎顔愰柧鐑樺姬閺佹挳銆夐敍灞剧垼妫版ɑ鐖幃顒佽癁閸︺劌鍞寸€归€涚娑撳绱濇＃鏍х潌閻ｆ瑧娅ч弨鎯ф躬濠婃艾濮╅崘鍛啇閸愬懘鍎撮敍? * - 娑撳秵鏁幐?HDS 閻ㄥ嫯顔曟径鍥ф礀闁偓娑撹櫣鍑?ArkUI 閻楀牊婀伴敍鍫ｎ潌 `useHdsHeader`閿涘鈧? *
 * 閻劍纭堕敍? * ```ts
 * PageScaffold({
 *   pageTitle: '閸氬骸褰撮弮銉ョ箶',
 *   pageSubtitle: '閸?25 閺壜ゎ唶瑜?,
 *   showBack: true,
 *   onBack: () => this.onBack(),
 *   menuItems: [{ label: '濞撳懐鈹?, type: TextStyleMode.NORMAL, action: () => this.onClear() }],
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

  /** 閺嶅洭顣介弽蹇斺偓濠氱彯鎼达讣绱欓悩鑸碘偓浣圭埉 + HDS mini 閺嶅洭顣介弽?56vp閿涘绱濇笟娑滃殰瀵?List / Scroll 閻ｆ瑧娅ч妴?*/
  @State private headerSpace: number = 0;
  /** 閼奉亜缂撳姘З鐎圭懓娅掗惃鍕€夐棃銏ｎ嚢閸欐牗鐖ｆ０妯荤埉妤傛ê瀹抽惃?AppStorage 闁款喓鈧?*/
  @Prop headerSpaceKey: string = '';

  /** 妞ょ敻娼伴弽鍥暯閵?*/
  @Prop pageTitle: string = '';
  /** 妞ょ敻娼伴崜顖涚垼妫版﹫绱濇稉铏光敄閺冩湹绗夐弰鍓с仛閵?*/
  @Prop pageSubtitle: string = '';
  /** 閺勵垰鎯侀弰鍓с仛鏉╂柨娲栭幐澶愭尦閵?*/
  @Prop showBack: boolean = false;
  /** 閼奉亜缂?List 妞ょ敻娼伴惃鍕浕鐏炲繒鏆€閻у€燁洬閻╂牕鈧》绱檝p閿涘绱?1 鐞涖劎銇氭担璺ㄦ暏閺嶅洭顣介弽蹇撶杽濞村鐝惔锔衡偓?*/
  @Prop contentTopInset: number = -1;
  /** 鏉╂柨娲栭崶鐐剁殶閵?*/
  onBack: () => void = () => {
  };
  /** HDS 閸樼喓鏁撻懣婊冨礋妞ょ櫢绱欓弬鍥ㄦ拱閹存牕娴橀弽鍥风礆閵?*/
  @Prop menuItems: HdsNavigationMenuItemOptions[] = [];
  /** 閺勵垰鎯佹担璺ㄦ暏閼奉亜鐣炬稊澶婂礁娓氀勬惙娴ｆ粌灏敍鍧皌ackBuilder閿涘鈧?*/
  @Prop hasHeaderOverlay: boolean = false;

  /** 閺勵垰鎯侀悽鍗烆啇閸ｃ劌鍨卞鐑樼泊閸斻劏顫嬮崶淇扁偓?*/
  @Prop scrollable: boolean = true;
  /** 閼奉亜缂?List / Scroll 閻?Scroller閿涘奔绶?HDS 閺嶅洭顣介弽蹇曠拨鐎规碍绮撮崝銊︽櫏閺嬫嚎鈧?*/
  @Prop pageScrollers: Scroller[] = [];
  /** 濠婃艾濮╅崘鍛啇閺堫偄鐔０婵嗩樆閻ｆ瑧娅ч妴?*/
  @Prop contentBottomSpace: number = 0;
  /** 閺勵垰鎯佸〒鍙夌厠鎼存洟鍎撮崶鍝勭暰閸栨亽鈧?*/
  @Prop hasFooter: boolean = false;
  /** 閺勵垰鎯侀崷銊ョ俺闁劑顣╅悾娆愬閸斿灝灏妴?*/
  @Prop reserveBottom: boolean = true;
  /** 妞ょ敻娼版惔鏇″閵?*/
  @Prop pageBackground: string = '';

  /** 濠婃艾濮╁鈧慨?缂佹挻娼崶鐐剁殶閵?*/
  onScrollStart: () => void = () => {
  };
  onScrollStop: () => void = () => {
  };

  @Builder
  emptyBuilder() {
  }

  /** 妞ょ敻娼版稉璁崇秼閵?*/
  @BuilderParam content: () => void = this.emptyBuilder;
  /** 鎼存洟鍎撮崶鍝勭暰閸栨亽鈧?*/
  @BuilderParam footer: () => void = this.emptyBuilder;
  /** 鐟曞棛娲婄仦鍌︾礄瀵湱鐛ラ妴渚€浼勭純鈺冪搼閿涘鈧?*/
  @BuilderParam overlayContent: () => void = this.emptyBuilder;
  /** 閼奉亜鐣炬稊澶婂礁娓氀勬惙娴ｆ粌灏敍灞炬杹閸?HDS 閺嶅洭顣介弽?stackBuilder 娑擃厹鈧?*/
  @BuilderParam headerOverlay: () => void = this.emptyBuilder;

  private readonly scroll: Scroller = new Scroller();

  aboutToAppear(): void {
    this.syncHeaderSpace();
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
    return Dimens.GAP_SM + 2;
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
              }
              .width('100%')
              .height('100%')
              .scrollBar(BarState.Off)
              .edgeEffect(EdgeEffect.Spring)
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
        scrollEffectOpts: {
          enableScrollEffect: true,
          scrollEffectType: ScrollEffectType.GRADIENT_BLUR,
          blurEffectiveStartOffset: LengthMetrics.vp(0),
          blurEffectiveEndOffset: LengthMetrics.vp(56)
        },
        originalStyle: {
          backgroundStyle: {
            backgroundColor: Color.Transparent
          },
          contentStyle: {
            titleStyle: {
              mainTitleColor: $r('sys.color.font_primary'),
              subTitleColor: $r('sys.color.font_secondary')
            },
            backIconStyle: {
              iconColor: $r('sys.color.font_primary')
            },
            menuStyle: {
              iconColor: $r('sys.color.font_primary')
            }
          }
        },
        scrollEffectStyle: {
          backgroundStyle: {
            backgroundColor: Color.Transparent
          },
          contentStyle: {
            titleStyle: {
              mainTitleColor: $r('sys.color.font_primary'),
              subTitleColor: $r('sys.color.font_secondary')
            },
            backIconStyle: {
              iconColor: $r('sys.color.font_primary')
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