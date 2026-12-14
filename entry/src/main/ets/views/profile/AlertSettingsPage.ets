import { AppRepository } from '../../data/AppRepository';
import { AlertThresholds } from '../../model/AlertThresholds';
import { PageScaffold } from '../../components/PageScaffold';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { Dimens } from '../../theme/Dimens';

/**
 * 告警设置：统一调整温度、烟雾、倾角与低电量阈值。
 */
@Component
export struct AlertSettingsPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  onBack: () => void = () => {
  };
  onSaved: () => void = () => {
  };
  onToast: (message: string) => void = () => {
  };

  @State private tempHigh: string = '40';
  @State private smokeLimit: string = '50';
  @State private tiltLimit: string = '15';
  @State private batteryLow: string = '20';
  @State private errorText: string = '';

  aboutToAppear(): void {
    const thresholds: AlertThresholds = AppRepository.getInstance().getAlertThresholds();
    this.tempHigh = thresholds.tempHigh.toString();
    this.smokeLimit = thresholds.smokeLimit.toString();
    this.tiltLimit = thresholds.tiltLimit.toString();
    this.batteryLow = thresholds.batteryLow.toString();
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private save(): void {
    const temp: number = Number.parseFloat(this.tempHigh);
    const smoke: number = Number.parseFloat(this.smokeLimit);
    const tilt: number = Number.parseFloat(this.tiltLimit);
    const battery: number = Number.parseFloat(this.batteryLow);
    if (Number.isNaN(temp) || Number.isNaN(smoke) || Number.isNaN(tilt) || Number.isNaN(battery)) {
      this.errorText = '请填写完整的数值';
      return;
    }
    if (temp <= 0 || temp > 100) {
      this.errorText = '温度阈值需在 1~100℃ 之间';
      return;
    }
    if (smoke <= 0 || smoke > 1000) {
      this.errorText = '烟雾阈值需在 1~1000 之间';
      return;
    }
    if (tilt <= 0 || tilt > 90) {
      this.errorText = '倾角阈值需在 1~90° 之间';
      return;
    }
    if (battery <= 0 || battery > 100) {
      this.errorText = '低电量阈值需在 1~100% 之间';
      return;
    }
    const thresholds: AlertThresholds = new AlertThresholds();
    thresholds.tempHigh = temp;
    thresholds.smokeLimit = smoke;
    thresholds.tiltLimit = tilt;
    thresholds.batteryLow = battery;
    AppRepository.getInstance().updateAlertThresholds(thresholds);
    this.onToast('告警阈值已保存');
    this.onSaved();
    this.onBack();
  }

  @Builder
  private thresholdField(label: string, desc: string, value: string, unit: string,
    onChange: (value: string) => void) {
    Column({ space: 8 }) {
      Row() {
        Text(label)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.scheme().textPrimary)
        Blank()
        Text(desc)
          .fontSize(10)
          .fontColor(this.scheme().textTertiary)
      }
      .width('100%')

      Row({ space: 8 }) {
        TextInput({ text: value })
          .layoutWeight(1)
          .height(42)
          .type(InputType.Number)
          .fontSize(14)
          .fontColor(this.scheme().textPrimary)
          .backgroundColor(this.scheme().surface)
          .borderRadius(10)
          .border({ width: 1, color: this.scheme().border })
          .onChange((text: string) => onChange(text))
        Text(unit)
          .width(28)
          .fontSize(12)
          .fontColor(this.scheme().textSecondary)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding(12)
    .borderRadius(14)
    .backgroundColor(this.scheme().surfaceMuted)
  }

  @Builder
  private pageContent() {
    Column({ space: 12 }) {
      this.thresholdField('机巢温度上限', '1~100℃', this.tempHigh, '℃',
        (value: string) => this.tempHigh = value)
      this.thresholdField('烟雾浓度上限', '1~1000', this.smokeLimit, '',
        (value: string) => this.smokeLimit = value)
      this.thresholdField('机巢倾角上限', '1~90°', this.tiltLimit, '°',
        (value: string) => this.tiltLimit = value)
      this.thresholdField('低电量阈值', '1~100%', this.batteryLow, '%',
        (value: string) => this.batteryLow = value)

      if (this.errorText.length > 0) {
        Text(this.errorText)
          .width('100%')
          .fontSize(11)
          .fontColor(this.scheme().danger)
          .padding({ left: 4, right: 4 })
      }

      Button('保存设置')
        .width('100%')
        .height(46)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.scheme().onAccent)
        .backgroundColor(this.scheme().accent)
        .borderRadius(Dimens.RADIUS_PILL)
        .margin({ top: 8 })
        .onClick(() => this.save())
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 6, bottom: 24 })
  }

  build() {
    PageScaffold({
      pageTitle: '告警设置',
      pageSubtitle: '',
      showBack: true,
      onBack: () => this.onBack(),
      contentBottomSpace: 24,
      content: this.pageContent.bind(this)
    })
  }
}