import { Dimens } from '../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';

/** 首页轮播单项。 */
class HomeBannerSlide {
  image: Resource;
  title: string;
  subtitle: string;

  constructor(image: Resource, title: string, subtitle: string) {
    this.image = image;
    this.title = title;
    this.subtitle = subtitle;
  }
}

/** 首页 Banner 轮播。 */
@Component
export struct HomeBanner {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop bannerHeight: number = Dimens.HOME_BANNER_NARROW;
  /** 自动轮播间隔：3 秒一轮。 */
  @Prop autoPlayInterval: number = 3000;
  onLearnMore: (index: number) => void = () => {
  };

  @State private activeIndex: number = 0;
  @State private autoPlay: boolean = true;

  private readonly controller: SwiperController = new SwiperController();
  private resumeTimer: number = -1;

  private readonly slides: HomeBannerSlide[] = [
    new HomeBannerSlide($r('app.media.home_banner_1'), '智能机巢 · 守护蓝天',
      '无人机自动机巢环境监测与远程管控系统'),
    new HomeBannerSlide($r('app.media.home_banner_2'), '低空巡检 · 一触即达',
      '航线规划、状态回传与远程控制集中管理'),
    new HomeBannerSlide($r('app.media.home_banner_3'), '环境感知 · 全域可视',
      '温度、湿度、光照与舱内安全状态实时掌握'),
    new HomeBannerSlide($r('app.media.home_banner_4'), '随时起飞 · 高效运维',
      '告警联动、充电管理与设备接入一体化协同')
  ];

  aboutToDisappear(): void {
    if (this.resumeTimer !== -1) {
      clearTimeout(this.resumeTimer);
      this.resumeTimer = -1;
    }
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private pause(): void {
    this.autoPlay = false;
    if (this.resumeTimer !== -1) {
      clearTimeout(this.resumeTimer);
      this.resumeTimer = -1;
    }
  }

  private resume(delay: number): void {
    if (this.resumeTimer !== -1) {
      clearTimeout(this.resumeTimer);
    }
    this.resumeTimer = setTimeout(() => {
      this.autoPlay = true;
      this.resumeTimer = -1;
    }, delay);
  }

  @Builder
  private arrow(symbol: Resource, previous: boolean) {
    Stack({ alignContent: Alignment.Center }) {
      SymbolGlyph(symbol)
        .fontSize(18)
        .fontColor([Color.White])
    }
    .width(36)
    .height(36)
    .borderRadius(18)
    .backgroundColor('rgba(10, 32, 62, 0.28)')
    .border({ width: 1, color: 'rgba(255, 255, 255, 0.36)' })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.86 })
    .onClick(() => {
      this.pause();
      if (previous) {
        this.controller.showPrevious();
      } else {
        this.controller.showNext();
      }
      this.resume(5000);
    })
  }

  @Builder
  private slideContent(slide: HomeBannerSlide, index: number) {
    Stack({ alignContent: Alignment.BottomStart }) {
      Image(slide.image)
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)

      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 0,
          colors: [
            ['rgba(5, 22, 48, 0.62)', 0.0],
            ['rgba(5, 22, 48, 0.10)', 0.72],
            ['rgba(5, 22, 48, 0.00)', 1.0]
          ]
        })

      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 90,
          colors: [
            ['rgba(6, 27, 58, 0.02)', 0.0],
            ['rgba(6, 27, 58, 0.18)', 0.42],
            [this.scheme().homeHeroScrim, 1.0]
          ]
        })

      Row({ space: 8 }) {
        Image($r('app.media.startIcon'))
          .width(26)
          .height(26)
          .borderRadius(8)
        Text('UAVNEST')
          .fontSize(10)
          .fontWeight(FontWeight.Medium)
          .fontColor('rgba(255, 255, 255, 0.82)')
          .letterSpacing(1.2)
      }
      .position({ x: 20, y: 16 })

      Column({ space: 8 }) {
        Text(slide.title)
          .fontSize(this.bannerHeight >= Dimens.HOME_BANNER_WIDE ? 28 : 23)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(slide.subtitle)
          .fontSize(Dimens.FONT_SMALL)
          .fontColor('rgba(255, 255, 255, 0.86)')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Row({ space: 4 }) {
          Text('了解更多')
            .fontSize(Dimens.FONT_SMALL)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
          SymbolGlyph($r('sys.symbol.chevron_right'))
            .fontSize(12)
            .fontColor([Color.White])
        }
        .padding({ left: 14, right: 12, top: 7, bottom: 7 })
        .borderRadius(Dimens.RADIUS_PILL)
        .backgroundColor('rgba(255, 255, 255, 0.18)')
        .border({ width: 1, color: 'rgba(255, 255, 255, 0.46)' })
        .margin({ top: 4 })
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
        .onClick(() => this.onLearnMore(index))
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding({ left: 60, right: 60, bottom: 34 })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private dots() {
    Row({ space: 6 }) {
      ForEach(this.slides, (slide: HomeBannerSlide, index: number) => {
        Row()
          .width(this.activeIndex === index ? 18 : 6)
          .height(6)
          .borderRadius(3)
          .backgroundColor(this.activeIndex === index ? '#FFFFFF' : 'rgba(255, 255, 255, 0.45)')
          .animation({ duration: 220, curve: Curve.EaseOut })
      }, (slide: HomeBannerSlide, index: number) => index.toString())
    }
    .position({ x: 0, y: this.bannerHeight - 24 })
    .width('100%')
    .justifyContent(FlexAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Swiper(this.controller) {
        ForEach(this.slides, (slide: HomeBannerSlide, index: number) => {
          this.slideContent(slide, index)
        }, (slide: HomeBannerSlide, index: number) => index.toString())
      }
      .width('100%')
      .height('100%')
      .loop(true)
      .autoPlay(this.autoPlay)
      .interval(this.autoPlayInterval)
      .duration(480)
      .indicator(false)
      .onChange((index: number) => {
        this.activeIndex = index;
      })
      .onTouch((event: TouchEvent) => {
        if (event.type === TouchType.Down) {
          this.pause();
        } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
          this.resume(6000);
        }
      })

      Row() {
        this.arrow($r('sys.symbol.chevron_left'), true)
        Blank()
        this.arrow($r('sys.symbol.chevron_right'), false)
      }
      .width('100%')
      .height('100%')
      .padding({ left: 14, right: 14 })
      .hitTestBehavior(HitTestMode.Transparent)
      .zIndex(2)

      this.dots()
    }
    .width('100%')
    .height(this.bannerHeight)
    .borderRadius(Dimens.HOME_CARD_RADIUS)
    .clip(true)
    .shadow({ radius: 18, color: this.scheme().shadow, offsetX: 0, offsetY: 8 })
  }
}