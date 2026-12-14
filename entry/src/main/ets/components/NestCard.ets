import {
  formatBattery,
  formatReading,
  formatRelativeTime,
  lidText,
  workModeText
} from '../common/Formatters';
import { Nest, NestStatus } from '../model/Nest';
import { MiniMetric } from './MiniMetric';
import { StatusChip } from './StatusChip';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/** 机巢卡片。 */
@Component
export struct NestCard {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop nest: Nest = new Nest();
  @Prop selectMode: boolean = false;
  @Prop selected: boolean = false;
  /** 是否已加入地图常用机巢（仅展示星标）。 */
  @Prop favorite: boolean = false;
  onOpen: () => void = () => {
  };
  onToggleSelect: () => void = () => {
  };
  onLongPress: () => void = () => {
  };

  /** 长按已触发删除，松手后的点击需要被忽略，避免误进详情页。 */
  private suppressClick: boolean = false;
  private suppressTimer: number = -1;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private chargingValue(): string {
    return formatBattery(this.nest.battery);
  }

  /**
   * 长按后短暂屏蔽点击；重复长按时重置计时，避免误吞后续点击。
   */
  private suppressNextClick(): void {
    this.suppressClick = true;
    if (this.suppressTimer !== -1) {
      clearTimeout(this.suppressTimer);
    }
    this.suppressTimer = setTimeout(() => {
      this.suppressClick = false;
      this.suppressTimer = -1;
    }, 600);
  }

  build() {
    Column() {
      Row({ space: Dimens.GAP_SM }) {
        if (this.selectMode) {
          Stack({ alignContent: Alignment.Center }) {
            if (this.selected) {
              SymbolGlyph($r('sys.symbol.checkmark'))
                .fontSize(Dimens.FONT_CAPTION)
                .fontColor([Color.White])
            }
          }
          .width(20)
          .height(20)
          .borderRadius(10)
          .backgroundColor(this.selected ? this.scheme().accent : Color.Transparent)
          .border({
            width: 1.5,
            color: this.selected ? this.scheme().accent : this.scheme().textDisabled
          })
        } else {
          Row()
            .width(8)
            .height(8)
            .borderRadius(4)
            .backgroundColor(this.nest.status === NestStatus.Online ? this.scheme().statusOnline :
              this.nest.status === NestStatus.Alarm ? this.scheme().statusAlarm :
                this.nest.status === NestStatus.Charging ? this.scheme().statusCharging : this.scheme().statusOffline)
        }
        Text(this.nest.name)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        StatusChip({ status: this.nest.status })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Text(this.nest.deviceId + ' · ' + this.nest.address)
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: Dimens.GAP_XS })
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Row({ space: Dimens.GAP_SM }) {
        MiniMetric({
          value: formatReading(this.nest.temperature, 1),
          unit: '℃',
          label: '温度'
        })
        MiniMetric({
          value: formatReading(this.nest.humidity),
          unit: '%',
          label: '湿度'
        })
        MiniMetric({
          value: formatReading(this.nest.illuminance),
          unit: 'lx',
          label: '光照'
        })
        MiniMetric({
          value: this.chargingValue(),
          unit: '',
          label: '电池'
        })
      }
      .width('100%')
      .margin({ top: Dimens.GAP_MD })

      Row() {
        Text('舱盖 ' + lidText(this.nest.lid) + ' · ' + workModeText(this.nest.mode) + ' 模式')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
          .layoutWeight(1)
        Text('更新于 ' + formatRelativeTime(this.nest.updatedAt))
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.nest.status === NestStatus.Alarm ? this.scheme().danger : this.scheme().textTertiary)
        if (this.favorite) {
          SymbolGlyph($r('sys.symbol.star_fill'))
            .fontSize(11)
            .fontColor([this.scheme().accent])
            .margin({ left: 4 })
        }
      }
      .width('100%')
      .margin({ top: Dimens.GAP_MD })
    }
    .width('100%')
    .padding(Dimens.CARD_PADDING)
    .borderRadius(Dimens.RADIUS_MEDIUM)
    .backgroundColor(this.scheme().surface)
    .border({
      width: this.selected ? 1.5 : 1,
      color: this.selected ? this.scheme().accent : this.scheme().border
    })
    .shadow({ radius: 10, color: this.scheme().shadow, offsetX: 0, offsetY: 3 })
    .animation({ duration: 180, curve: Curve.EaseOut })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.975 })
    .onClick(() => {
      // 长按已经弹出删除确认，松手后的点击不再进入详情。
      if (this.suppressClick) {
        return;
      }
      if (this.selectMode) {
        this.onToggleSelect();
      } else {
        this.onOpen();
      }
    })
    .parallelGesture(LongPressGesture({ repeat: false, duration: 500 })
      .onAction(() => {
        if (!this.selectMode) {
          this.suppressClick = true;
          this.onLongPress();
        }
      })
      .onActionEnd(() => {
        this.suppressNextClick();
      })
      .onActionCancel(() => {
        this.suppressNextClick();
      }))
  }
}
