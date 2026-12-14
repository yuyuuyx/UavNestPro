import { Dimens } from '../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';

/** 统计卡的语义色调。 */
export enum StatTone {
  Blue = 0,
  Green = 1,
  Red = 2,
  Amber = 3,
  Gray = 4
}

/**
 * 首页统计卡。
 *
 * 渐变底与图标强调色由色调 + 当前主题在组件内部计算，保证切换深色模式时
 * 卡片底色能立即跟随主题，而不是停留在父组件上一次传入的浅色值。
 */
@Component
export struct HomeStatCard {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop symbol: Resource = $r('sys.symbol.house');
  @Prop value: string = '0';
  @Prop label: string = '';
  @Prop tone: StatTone = StatTone.Blue;
  onTap: () => void = () => {
  };

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private accent(): string {
    if (this.tone === StatTone.Green) {
      return this.scheme().statGreenAccent;
    }
    if (this.tone === StatTone.Red) {
      return this.scheme().statRedAccent;
    }
    if (this.tone === StatTone.Amber) {
      return this.scheme().statAmberAccent;
    }
    if (this.tone === StatTone.Gray) {
      return this.scheme().statusOffline;
    }
    return this.scheme().statBlueAccent;
  }

  private gradientStart(): string {
    if (this.tone === StatTone.Green) {
      return this.scheme().statGreenStart;
    }
    if (this.tone === StatTone.Red) {
      return this.scheme().statRedStart;
    }
    if (this.tone === StatTone.Amber) {
      return this.scheme().statAmberStart;
    }
    if (this.tone === StatTone.Gray) {
      return this.scheme().statusOfflineSoft;
    }
    return this.scheme().statBlueStart;
  }

  private gradientEnd(): string {
    if (this.tone === StatTone.Green) {
      return this.scheme().statGreenEnd;
    }
    if (this.tone === StatTone.Red) {
      return this.scheme().statRedEnd;
    }
    if (this.tone === StatTone.Amber) {
      return this.scheme().statAmberEnd;
    }
    if (this.tone === StatTone.Gray) {
      return this.scheme().homeGlass;
    }
    return this.scheme().statBlueEnd;
  }

  build() {
    Row({ space: 10 }) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph(this.symbol)
          .fontSize(20)
          .fontColor([this.accent()])
      }
      .width(38)
      .height(38)
      .borderRadius(13)
      .backgroundColor(this.scheme().homeChip)

      Column({ space: 2 }) {
        Text(this.value)
          .fontSize(26)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.label)
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .layoutWeight(1)
    .height(82)
    .padding({ left: 14, right: 12, top: 10, bottom: 10 })
    .alignItems(VerticalAlign.Center)
    .borderRadius(Dimens.HOME_CARD_RADIUS)
    .linearGradient({
      angle: 135,
      colors: [[this.gradientStart(), 0.0], [this.gradientEnd(), 1.0]]
    })
    .border({ width: 1, color: this.scheme().homeGlassBorder })
    .shadow({ radius: 14, color: this.scheme().shadow, offsetX: 0, offsetY: 5 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.95 })
    .onClick(() => this.onTap())
  }
}