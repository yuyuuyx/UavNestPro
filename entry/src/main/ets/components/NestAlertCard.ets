import { AlertLevel, AlertRecord, AlertState, AlertType } from '../model/Alert';
import { formatClock, formatReading } from '../common/Formatters';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';

/**
 * 机巢告警卡。
 *
 * 当机巢存在未处理告警时插在三维模型与地图之间：告警类型、严重告警徽标、
 * 监测数值 / 阈值 / 超出量、发生时间与处理状态。颜色全部取当前主题，
 * 浅色模式为浅底红字，深色模式为深色卡面，多条告警可并排自适应宽度。
 */
@Component
export struct NestAlertCard {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop alert: AlertRecord = new AlertRecord();
  @Prop nestName: string = '';

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private title(): string {
    if (this.alert.type === AlertType.Temperature) {
      return '机巢温度告警';
    }
    if (this.alert.type === AlertType.Smoke) {
      return '机巢烟雾告警';
    }
    if (this.alert.type === AlertType.Water) {
      return '机巢水浸告警';
    }
    if (this.alert.type === AlertType.LidTimeout) {
      return '机巢舱盖超时告警';
    }
    if (this.alert.type === AlertType.Intrusion) {
      return '机巢人体入侵告警';
    }
    if (this.alert.type === AlertType.Battery) {
      return '机巢低电量告警';
    }
    return '机巢倾角告警';
  }

  private icon(): Resource {
    if (this.alert.type === AlertType.Temperature) {
      return $r('sys.symbol.thermometer');
    }
    if (this.alert.type === AlertType.Smoke) {
      return $r('sys.symbol.smoke_fill');
    }
    if (this.alert.type === AlertType.Water) {
      return $r('sys.symbol.drop');
    }
    return $r('sys.symbol.exclamationmark_triangle');
  }

  private levelText(): string {
    if (this.alert.level === AlertLevel.Critical) {
      return '严重告警';
    }
    if (this.alert.level === AlertLevel.Warning) {
      return '告警';
    }
    return '提示';
  }

  private levelColor(): string {
    if (this.alert.level === AlertLevel.Critical) {
      return this.scheme().danger;
    }
    if (this.alert.level === AlertLevel.Warning) {
      return this.scheme().warning;
    }
    return this.scheme().textSecondary;
  }

  private levelBackground(): string {
    if (this.alert.level === AlertLevel.Critical) {
      return this.scheme().dangerSoft;
    }
    if (this.alert.level === AlertLevel.Warning) {
      return this.scheme().warningSoft;
    }
    return this.scheme().surfaceMuted;
  }

  private valueText(): string {
    if (this.alert.binary) {
      return '已触发';
    }
    return formatReading(this.alert.value, this.alert.unit === '℃' ? 1 : 0) + this.alert.unit;
  }

  private thresholdText(): string {
    if (this.alert.binary) {
      return '阈值 触发即告警';
    }
    return '阈值 ' + formatReading(this.alert.threshold, this.alert.unit === '℃' ? 1 : 0) + this.alert.unit;
  }

  private exceedText(): string {
    if (this.alert.binary) {
      return '开关量告警 · 请及时到现场处理';
    }
    if (this.alert.type === AlertType.Battery) {
      return '低于设定阈值 ' + formatReading(this.alert.threshold - this.alert.value, 0) + this.alert.unit;
    }
    const diff: number = this.alert.value - this.alert.threshold;
    if (diff > 0) {
      return '超出设定阈值 ' + formatReading(diff, this.alert.unit === '℃' ? 1 : 0) + this.alert.unit;
    }
    return '达到告警条件 · 请及时处理';
  }

  private stateText(): string {
    return this.alert.state === AlertState.Done ? '已处理' : '待处理';
  }

  private stateColor(): string {
    return this.alert.state === AlertState.Done ? this.scheme().success : this.scheme().warning;
  }

  private stateBackground(): string {
    return this.alert.state === AlertState.Done ? this.scheme().successSoft : this.scheme().warningSoft;
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 12 }) {
        Stack({ alignContent: Alignment.Center }) {
          SymbolGlyph(this.icon())
            .fontSize(22)
            .fontColor([this.scheme().danger])
        }
        .width(44)
        .height(44)
        .borderRadius(14)
        .backgroundColor(this.scheme().dangerSoft)

        Column({ space: 3 }) {
          Text(this.title())
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.nestName)
            .fontSize(11)
            .fontColor(this.scheme().textTertiary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Text(this.levelText())
          .fontSize(10)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.levelColor())
          .padding({ left: 9, right: 9, top: 4, bottom: 4 })
          .borderRadius(Dimens.RADIUS_PILL)
          .backgroundColor(this.levelBackground())
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Column({ space: 6 }) {
        Text('监测数值')
          .fontSize(10)
          .fontColor(this.scheme().textTertiary)
        Row({ space: 6 }) {
          Text(this.valueText())
            .fontSize(32)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().danger)
            .maxLines(1)
          Text(this.thresholdText())
            .fontSize(11)
            .fontColor(this.scheme().textSecondary)
            .margin({ bottom: 6 })
        }
        .width('100%')
        .alignItems(VerticalAlign.Bottom)

        Text(this.exceedText())
          .fontSize(11)
          .fontColor(this.scheme().textSecondary)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding(12)
      .borderRadius(12)
      .backgroundColor(this.scheme().surfaceMuted)

      Row() {
        Text('发生时间：' + formatClock(this.alert.time))
          .fontSize(11)
          .fontColor(this.scheme().textTertiary)
          .maxLines(1)
          .layoutWeight(1)
        Text(this.stateText())
          .fontSize(10)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.stateColor())
          .padding({ left: 9, right: 9, top: 3, bottom: 3 })
          .borderRadius(Dimens.RADIUS_PILL)
          .backgroundColor(this.stateBackground())
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.alert.state === AlertState.Done) {
        Text('处理人：' + (this.alert.handledBy.length > 0 ? this.alert.handledBy : '系统'))
          .width('100%')
          .textAlign(TextAlign.Start)
          .fontSize(11)
          .fontColor(this.scheme().textSecondary)
          .maxLines(1)
          .margin({ top: 6 })
      }
    }
    .width('100%')
    .padding(14)
    .borderRadius(18)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 16, color: this.scheme().shadow, offsetX: 0, offsetY: 6 })
  }
}