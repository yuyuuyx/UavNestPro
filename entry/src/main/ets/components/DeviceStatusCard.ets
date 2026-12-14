import { HomeFilter } from '../viewmodel/NestFilter';
import { Dimens } from '../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';

/** 首页设备运行概况：在线 / 告警 / 充电 / 离线数量与占比。 */
@Component
export struct DeviceStatusCard {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop online: number = 0;
  @Prop alarm: number = 0;
  @Prop charging: number = 0;
  @Prop offline: number = 0;
  onTap: (filter: HomeFilter) => void = () => {
  };
  @Prop @Watch('onPlayTokenChanged') playToken: number = 0;
  @State private barGrow: number = 0;
  private growTimer: number = -1;
  private resetTimer: number = -1;

  aboutToAppear(): void {
    if (this.playToken > 0) {
      this.animateBar();
    }
  }

  aboutToDisappear(): void {
    if (this.growTimer >= 0) {
      clearTimeout(this.growTimer);
      this.growTimer = -1;
    }
    if (this.resetTimer >= 0) {
      clearTimeout(this.resetTimer);
      this.resetTimer = -1;
    }
  }

  private onPlayTokenChanged(): void {
    this.animateBar();
  }

  private animateBar(): void {
    if (AppStorage.get<boolean>('instantCharts') === true) {
      this.barGrow = 1;
      return;
    }
    if (this.growTimer >= 0) {
      clearTimeout(this.growTimer);
    }
    if (this.resetTimer >= 0) {
      clearTimeout(this.resetTimer);
    }
    this.barGrow = 0;
    this.resetTimer = setTimeout(() => {
      this.getUIContext().animateTo({ duration: 1400, curve: Curve.EaseOut }, () => {
        this.barGrow = 1;
      });
    }, 16);
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private total(): number {
    return this.online + this.alarm + this.charging + this.offline;
  }

  /**
   * 状态分布条中的一段，点击进入对应状态设备列表。
   *
   * @param count 该状态设备数
   * @param color 状态色
   * @param filter 对应筛选
   */
  @Builder
  private segment(count: number, color: string, filter: HomeFilter) {
    if (count > 0) {
      Row()
        .height(10)
        .layoutWeight(count)
        .borderRadius(5)
        .backgroundColor(color)
        .onClick(() => this.onTap(filter))
    }
  }

  /**
   * 图例：状态色点 + 状态文字 + 数量，点击进入对应状态设备列表。
   *
   * @param color 状态色
   * @param label 状态文案
   * @param count 设备数
   * @param filter 对应筛选
   */
  @Builder
  private legend(color: string, label: string, count: number, filter: HomeFilter) {
    Row({ space: 5 }) {
      Row()
        .width(6)
        .height(6)
        .borderRadius(3)
        .backgroundColor(color)
      Text(label + ' ' + count.toString())
        .fontSize(Dimens.FONT_SMALL)
        .fontWeight(FontWeight.Medium)
        .fontColor(color)
        .maxLines(1)
    }
    .onClick(() => this.onTap(filter))
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 4 }) {
        Text('设备运行概况')
          .fontSize(Dimens.FONT_TITLE)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
        Blank()
        Text('共 ' + this.total().toString() + ' 台')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(10)
          .fontColor([this.scheme().textDisabled])
      }
      .width('100%')

      if (this.total() === 0) {
        Row()
          .width('100%')
          .height(10)
          .borderRadius(5)
          .backgroundColor(this.scheme().statusOfflineSoft)
      } else {
        Row({ space: 3 }) {
          this.segment(this.online, this.scheme().statusOnline, HomeFilter.Online)
          this.segment(this.alarm, this.scheme().statusAlarm, HomeFilter.Alarm)
          this.segment(this.charging, this.scheme().statusCharging, HomeFilter.Charging)
          this.segment(this.offline, this.scheme().statusOffline, HomeFilter.Offline)
        }
        .width((this.barGrow * 100).toString() + '%')
        .height(10)
      }

      Row() {
        this.legend(this.scheme().statusOnline, '在线', this.online, HomeFilter.Online)
        this.legend(this.scheme().statusAlarm, '告警', this.alarm, HomeFilter.Alarm)
        this.legend(this.scheme().statusCharging, '充电', this.charging, HomeFilter.Charging)
        this.legend(this.scheme().statusOffline, '离线', this.offline, HomeFilter.Offline)
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Dimens.CARD_PADDING)
    .borderRadius(Dimens.HOME_CARD_RADIUS)
    .backgroundColor(this.scheme().homeGlass)
    .border({ width: 1, color: this.scheme().homeGlassBorder })
    .shadow({ radius: 16, color: this.scheme().shadow, offsetX: 0, offsetY: 6 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.975 })
    .onClick(() => this.onTap(HomeFilter.All))
  }
}