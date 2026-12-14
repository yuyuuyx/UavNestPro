import { AppRepository } from '../../data/AppRepository';
import { AuthError, AuthResult } from '../../model/Auth';
import { PageScaffold } from '../../components/PageScaffold';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { Dimens } from '../../theme/Dimens';

/**
 * 账号安全：修改当前登录账号密码。
 */
@Component
export struct AccountSecurityPage {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  onBack: () => void = () => {
  };
  onPasswordChanged: () => void = () => {
  };
  onToast: (message: string) => void = () => {
  };

  @State private oldPassword: string = '';
  @State private newPassword: string = '';
  @State private confirmPassword: string = '';
  @State private errorText: string = '';

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private submit(): void {
    if (this.oldPassword.length === 0) {
      this.errorText = '请输入原密码';
      return;
    }
    if (this.newPassword.length < 6) {
      this.errorText = '新密码至少 6 位';
      return;
    }
    if (this.newPassword !== this.confirmPassword) {
      this.errorText = '两次输入的新密码不一致';
      return;
    }
    const result: AuthResult = AppRepository.getInstance()
      .changePassword(this.oldPassword, this.newPassword);
    if (!result.isSuccess()) {
      this.errorText = result.error === AuthError.WrongPassword ? '原密码不正确' : '修改失败，请重试';
      return;
    }
    this.onPasswordChanged();
  }

  @Builder
  private passwordField(label: string, placeholder: string, value: string,
    onChange: (value: string) => void) {
    Column({ space: 6 }) {
      Text(label)
        .width('100%')
        .fontSize(12)
        .fontColor(this.scheme().textSecondary)
      TextInput({ text: value, placeholder: placeholder })
        .width('100%')
        .height(44)
        .type(InputType.Password)
        .fontSize(14)
        .fontColor(this.scheme().textPrimary)
        .backgroundColor(this.scheme().surface)
        .borderRadius(12)
        .border({ width: 1, color: this.scheme().border })
        .onChange((text: string) => onChange(text))
    }
    .width('100%')
    .padding(12)
    .borderRadius(14)
    .backgroundColor(this.scheme().surfaceMuted)
  }

  @Builder
  private pageContent() {
    Column({ space: 12 }) {
      this.passwordField('原密码', '请输入当前密码', this.oldPassword,
        (value: string) => {
          this.oldPassword = value;
          this.errorText = '';
        })
      this.passwordField('新密码', '至少 6 位', this.newPassword,
        (value: string) => {
          this.newPassword = value;
          this.errorText = '';
        })
      this.passwordField('确认新密码', '再次输入新密码', this.confirmPassword,
        (value: string) => {
          this.confirmPassword = value;
          this.errorText = '';
        })

      if (this.errorText.length > 0) {
        Text(this.errorText)
          .width('100%')
          .fontSize(11)
          .fontColor(this.scheme().danger)
          .padding({ left: 4 })
      }

      Button('确认修改')
        .width('100%')
        .height(46)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.scheme().onAccent)
        .backgroundColor(this.scheme().accent)
        .borderRadius(Dimens.RADIUS_PILL)
        .margin({ top: 8 })
        .onClick(() => this.submit())
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 6, bottom: 24 })
  }

  build() {
    PageScaffold({
      pageTitle: '账号安全',
      pageSubtitle: '',
      showBack: true,
      onBack: () => this.onBack(),
      contentBottomSpace: 24,
      content: this.pageContent.bind(this)
    })
  }
}