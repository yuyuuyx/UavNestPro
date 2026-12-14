import { Validators } from '../../common/Validators';
import { AppConstants } from '../../common/AppConstants';
import { Dimens } from '../../theme/Dimens';
import { AppMaterial } from '../../common/AppMaterial';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { AppButton, ButtonKind } from '../../components/AppButton';
import { AppTextField } from '../../components/AppTextField';

/** 添加机巢底部弹窗。 */
@Component
export struct AddNestSheet {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  /** 底部手势区高度，由窗口层统一发布。 */
  @StorageProp('safeAreaBottom') bottomInset: number = 0;
  onCancel: () => void = () => {
  };
  onSubmit: (name: string, deviceId: string, longitude: number, latitude: number) => void = () => {
  };

  @State private name: string = '';
  @State private deviceId: string = '';
  @State private longitudeText: string = '';
  @State private latitudeText: string = '';
  @State private nameError: string = '';
  @State private deviceError: string = '';
  @State private coordinateError: string = '';

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private submit(): void {
    this.nameError = Validators.isBlank(this.name) ? '请输入机巢名称' : '';
    this.deviceError = Validators.isBlank(this.deviceId) ? '请输入设备 ID' : '';
    const longitude: number = Number(this.longitudeText.trim());
    const latitude: number = Number(this.latitudeText.trim());
    const invalid: boolean = Validators.isBlank(this.longitudeText) || Validators.isBlank(this.latitudeText) ||
      !isFinite(longitude) || !isFinite(latitude) ||
      longitude < AppConstants.MIN_LONGITUDE || longitude > AppConstants.MAX_LONGITUDE ||
      latitude < AppConstants.MIN_LATITUDE || latitude > AppConstants.MAX_LATITUDE;
    this.coordinateError = invalid ? '请输入有效经纬度（如 108.94 / 34.34）' : '';
    if (this.nameError.length > 0 || this.deviceError.length > 0 || invalid) {
      return;
    }
    this.onSubmit(this.name.trim(), this.deviceId.trim(), longitude, latitude);
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.scheme().scrim)
        .onClick(() => this.onCancel())

      Column() {
        Text('添加机巢')
          .width('100%')
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
        Text('录入设备名称、编号与 GPS 坐标')
          .width('100%')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
          .margin({ top: 5, bottom: Dimens.GAP_LG })

        Scroll() {
          Column() {
            AppTextField({
              label: '机巢名称',
              value: this.name,
              placeholder: '例如：无人机机巢-06',
              compact: true,
              maxLength: 32,
              errorText: this.nameError,
              onValueChange: (value: string) => {
                this.name = value;
                this.nameError = '';
              }
            })

            Row().height(Dimens.GAP_MD)

            AppTextField({
              label: '设备 ID',
              value: this.deviceId,
              placeholder: '例如：DN-2026-06',
              compact: true,
              maxLength: 32,
              errorText: this.deviceError,
              onValueChange: (value: string) => {
                this.deviceId = value;
                this.deviceError = '';
              }
            })

            Row().height(Dimens.GAP_MD)

            Text('经度 / 纬度')
              .width('100%')
              .fontSize(Dimens.FONT_SMALL)
              .fontColor(this.scheme().textTertiary)
              .margin({ bottom: Dimens.GAP_SM })

            Row({ space: Dimens.GAP_SM }) {
              Column() {
                AppTextField({
                  value: this.longitudeText,
                  placeholder: '经度 108.94',
                  compact: true,
                  maxLength: 12,
                  errorText: '',
                  onValueChange: (value: string) => {
                    this.longitudeText = value;
                    this.coordinateError = '';
                  }
                })
              }
              .layoutWeight(1)

              Column() {
                AppTextField({
                  value: this.latitudeText,
                  placeholder: '纬度 34.34',
                  compact: true,
                  maxLength: 12,
                  errorText: '',
                  onValueChange: (value: string) => {
                    this.latitudeText = value;
                    this.coordinateError = '';
                  }
                })
              }
              .layoutWeight(1)
            }
            .width('100%')

            Text(this.coordinateError)
              .width('100%')
              .fontSize(Dimens.FONT_CAPTION)
              .fontColor(this.scheme().danger)
              .margin({ top: Dimens.GAP_XS, left: Dimens.GAP_SM })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
        .constraintSize({ maxHeight: 360 })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .friction(Dimens.SCROLL_FRICTION)
        .flingSpeedLimit(Dimens.FLING_SPEED_LIMIT)

        Row({ space: Dimens.GAP_SM }) {
          Column() {
            AppButton({
              label: '取消',
              kind: ButtonKind.Secondary,
              compact: true,
              onTap: () => this.onCancel()
            })
          }
          .layoutWeight(1)

          Column() {
            AppButton({
              label: '添加',
              kind: ButtonKind.Primary,
              compact: true,
              onTap: () => this.submit()
            })
          }
          .layoutWeight(1)
        }
        .width('100%')
        .margin({ top: Dimens.GAP_LG })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 22, right: 22, top: 22, bottom: 22 + this.bottomInset })
      .borderRadius({ topLeft: 24, topRight: 24 })
      .backgroundColor(this.scheme().surface)
      .systemMaterial(AppMaterial.panel())
      .shadow({ radius: 30, color: this.scheme().shadow, offsetX: 0, offsetY: -6 })
    }
    .width('100%')
    .height('100%')
  }
}
