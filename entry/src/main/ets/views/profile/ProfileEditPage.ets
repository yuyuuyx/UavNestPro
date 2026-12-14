import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { PageScaffold } from '../../components/PageScaffold';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { Dimens } from '../../theme/Dimens';

/**
 * 个人资料：修改昵称与头像。
 */
@Component
export struct ProfileEditPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop displayName: string = '';
  @Prop avatarUri: string = '';
  onBack: () => void = () => {
  };
  onSave: (displayName: string, avatarUri: string) => void = () => {
  };
  onToast: (message: string) => void = () => {
  };

  @State private name: string = '';
  @State private avatar: string = '';
  @State private errorText: string = '';

  aboutToAppear(): void {
    this.name = this.displayName;
    this.avatar = this.avatarUri;
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private syncInitial(): void {
    if (this.name.length === 0) {
      this.name = this.displayName;
    }
    if (this.avatar.length === 0) {
      this.avatar = this.avatarUri;
    }
  }

  private async chooseAvatar(): Promise<void> {
    try {
      const options: photoAccessHelper.PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 1;
      const picker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker();
      const result: photoAccessHelper.PhotoSelectResult = await picker.select(options);
      if (result.photoUris.length > 0) {
        this.avatar = result.photoUris[0];
      }
    } catch (error) {
      this.onToast('选择图片失败，请重试');
    }
  }

  private save(): void {
    if (this.name.trim().length === 0) {
      this.errorText = '昵称不能为空';
      return;
    }
    this.onSave(this.name.trim(), this.avatar);
  }

  @Builder
  private pageContent() {
    Column({ space: 16 }) {
      Column({ space: 8 }) {
        Stack({ alignContent: Alignment.Bottom }) {
          if (this.avatar.length > 0) {
            Image(this.avatar)
              .width(104)
              .height(104)
              .objectFit(ImageFit.Cover)
          } else {
            Text(this.name.length > 0 ? this.name.substring(0, 1).toUpperCase() : '?')
              .width(104)
              .height(104)
              .textAlign(TextAlign.Center)
              .fontSize(40)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
              .linearGradient({
                angle: 135,
                colors: [[this.scheme().avatarGradientStart, 0], [this.scheme().avatarGradientEnd, 1]]
              })
          }
          Row() {
            Text('更换头像')
              .fontSize(10)
              .fontColor(Color.White)
          }
          .width('100%')
          .height(24)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('rgba(0, 0, 0, 0.45)')
        }
        .width(104)
        .height(104)
        .borderRadius(52)
        .clip(true)
        .onClick(() => this.chooseAvatar())

        Text('点击头像选择图片')
          .fontSize(11)
          .fontColor(this.scheme().textTertiary)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .margin({ top: 8 })

      Column({ space: 8 }) {
        Text('昵称')
          .width('100%')
          .fontSize(12)
          .fontColor(this.scheme().textSecondary)
        TextInput({ text: this.name, placeholder: '请输入昵称' })
          .width('100%')
          .height(46)
          .fontSize(14)
          .maxLength(20)
          .fontColor(this.scheme().textPrimary)
          .backgroundColor(this.scheme().surface)
          .borderRadius(12)
          .border({ width: 1, color: this.scheme().border })
          .onChange((value: string) => {
            this.name = value;
            this.errorText = '';
          })
      }
      .width('100%')
      .padding(14)
      .borderRadius(16)
      .backgroundColor(this.scheme().surfaceMuted)

      if (this.errorText.length > 0) {
        Text(this.errorText)
          .width('100%')
          .fontSize(11)
          .fontColor(this.scheme().danger)
          .padding({ left: 4 })
      }

      Button('保存')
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
    .onAppear(() => this.syncInitial())
  }

  build() {
    PageScaffold({
      pageTitle: '个人资料',
      pageSubtitle: '',
      showBack: true,
      onBack: () => this.onBack(),
      contentBottomSpace: 24,
      content: this.pageContent.bind(this)
    })
  }
}