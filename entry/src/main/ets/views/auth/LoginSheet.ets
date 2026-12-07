import { AuthError, AuthResult } from '../../model/Auth';
import { Validators, ValidationError } from '../../common/Validators';
import { AppStrings, Language, languageOf } from '../../localization/AppStrings';
import { TextId } from '../../localization/TextId';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { AppButton, ButtonKind } from '../../components/AppButton';
import { AppIconButton } from '../../components/AppIconButton';
import { AppTextField } from '../../components/AppTextField';

/** 登录面板模式。 */
enum AuthMode {
  Login = 0,
  Register = 1
}

/** 底部弹出的登录 / 注册面板。 */
@Component
export struct LoginSheet {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop bottomInset: number = 0;

  onLogin: (username: string, password: string, remember: boolean) => AuthResult =
    (username: string, password: string, remember: boolean): AuthResult => AuthResult.success();
  onRegister: (username: string, password: string) => AuthResult =
    (username: string, password: string): AuthResult => AuthResult.success();
  onClose: () => void = () => {
  };

  @State private mode: AuthMode = AuthMode.Login;
  @State private username: string = '';
  @State private password: string = '';
  @State private confirmation: string = '';
  @State private usernameError: ValidationError = ValidationError.None;
  @State private passwordError: ValidationError = ValidationError.None;
  @State private confirmationError: ValidationError = ValidationError.None;
  @State private message: string = '';
  @State private messageIsError: boolean = true;
  @State private loading: boolean = false;
  @State private remember: boolean = true;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private language(): Language {
    return languageOf(this.languageCode);
  }

  private validationText(error: ValidationError): string {
    if (error === ValidationError.UsernameEmpty) {
      return AppStrings.text(TextId.ValidationUsernameEmpty, this.language());
    }
    if (error === ValidationError.UsernameLength) {
      return AppStrings.text(TextId.ValidationUsernameLength, this.language());
    }
    if (error === ValidationError.UsernameFormat) {
      return AppStrings.text(TextId.ValidationUsernameFormat, this.language());
    }
    if (error === ValidationError.PasswordEmpty) {
      return AppStrings.text(TextId.ValidationPasswordEmpty, this.language());
    }
    if (error === ValidationError.PasswordTooShort) {
      return AppStrings.text(TextId.ValidationPasswordShort, this.language());
    }
    if (error === ValidationError.PasswordTooLong) {
      return AppStrings.text(TextId.ValidationPasswordLong, this.language());
    }
    if (error === ValidationError.PasswordContainsSpace) {
      return AppStrings.text(TextId.ValidationPasswordSpace, this.language());
    }
    if (error === ValidationError.ConfirmationEmpty) {
      return AppStrings.text(TextId.ValidationConfirmationEmpty, this.language());
    }
    if (error === ValidationError.ConfirmationMismatch) {
      return AppStrings.text(TextId.ValidationConfirmationMismatch, this.language());
    }
    return '';
  }

  private authMessage(result: AuthResult): string {
    if (result.error === AuthError.Locked) {
      return AppStrings.format(TextId.LockedMessage, this.language(), result.lockSeconds.toString());
    }
    if (result.error === AuthError.UserNotFound) {
      return AppStrings.text(TextId.AuthUserNotFound, this.language());
    }
    if (result.error === AuthError.WrongPassword) {
      if (result.attemptsLeft > 0) {
        return AppStrings.format(TextId.AttemptsLeft, this.language(), result.attemptsLeft.toString());
      }
      return AppStrings.text(TextId.AuthWrongPassword, this.language());
    }
    if (result.error === AuthError.UsernameTaken) {
      return AppStrings.text(TextId.AuthUsernameTaken, this.language());
    }
    return '';
  }

  private submit(): void {
    this.usernameError = ValidationError.None;
    this.passwordError = ValidationError.None;
    this.confirmationError = ValidationError.None;
    this.message = '';
    this.messageIsError = true;

    const username: string = this.username.trim();
    this.usernameError = Validators.username(username);
    this.passwordError = Validators.password(this.password, this.mode === AuthMode.Login);
    if (this.mode === AuthMode.Register) {
      this.confirmationError = Validators.confirmation(this.confirmation, this.password);
    }
    if (this.usernameError !== ValidationError.None || this.passwordError !== ValidationError.None ||
      this.confirmationError !== ValidationError.None) {
      return;
    }

    this.loading = true;
    if (this.mode === AuthMode.Register) {
      const result: AuthResult = this.onRegister(username, this.password);
      this.loading = false;
      if (!result.isSuccess()) {
        this.message = this.authMessage(result);
        this.messageIsError = true;
        return;
      }
      this.mode = AuthMode.Login;
      this.username = username;
      this.password = '';
      this.confirmation = '';
      this.message = AppStrings.text(TextId.RegisterSuccess, this.language());
      this.messageIsError = false;
      return;
    }
    const result: AuthResult = this.onLogin(username, this.password, this.remember);
    this.loading = false;
    if (!result.isSuccess()) {
      this.password = '';
      this.message = this.authMessage(result);
      this.messageIsError = true;
    }
  }

  private switchMode(): void {
    this.mode = this.mode === AuthMode.Login ? AuthMode.Register : AuthMode.Login;
    this.message = '';
    this.usernameError = ValidationError.None;
    this.passwordError = ValidationError.None;
    this.confirmationError = ValidationError.None;
  }

  build() {
    Column() {
      Row()
        .width(36)
        .height(4)
        .borderRadius(2)
        .backgroundColor(this.scheme().border)
        .margin({ top: 10, bottom: Dimens.GAP_MD })

      Row({ space: Dimens.GAP_MD }) {
        Image($r('app.media.startIcon'))
          .width(38)
          .height(38)
          .borderRadius(10)
          .draggable(false)
        Column() {
          Text(AppStrings.text(TextId.AppName, this.language()))
            .fontSize(Dimens.FONT_BODY)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.scheme().textPrimary)
          Text(AppStrings.text(TextId.AppSubtitle, this.language()))
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
            .margin({ top: 3 })
        }
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
      .margin({ bottom: Dimens.GAP_LG })

      Scroll() {
        Column() {
          Row() {
            Text(AppStrings.text(this.mode === AuthMode.Login ? TextId.LoginTitle : TextId.RegisterTitle,
              this.language()))
              .fontSize(26)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.scheme().textPrimary)
            Blank()
            AppIconButton({
              symbol: $r('sys.symbol.xmark'),
              buttonSize: 32,
              iconSize: Dimens.FONT_BODY,
              onTap: () => this.onClose()
            })
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)

          Text(AppStrings.text(this.mode === AuthMode.Login ? TextId.LoginSubtitle : TextId.RegisterSubtitle,
            this.language()))
            .width('100%')
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.scheme().textTertiary)
            .margin({ top: 6, bottom: Dimens.GAP_LG })

          AppTextField({
            label: AppStrings.text(TextId.Account, this.language()),
            value: this.username,
            placeholder: AppStrings.text(TextId.AccountPlaceholder, this.language()),
            maxLength: 20,
            errorText: this.validationText(this.usernameError),
            onValueChange: (value: string) => {
              this.username = value;
              this.usernameError = ValidationError.None;
            }
          })

          Row().height(Dimens.GAP_MD)

          AppTextField({
            label: AppStrings.text(TextId.Password, this.language()),
            value: this.password,
            placeholder: AppStrings.text(this.mode === AuthMode.Login ? TextId.PasswordPlaceholder :
              TextId.RegisterPasswordPlaceholder, this.language()),
            password: true,
            maxLength: 32,
            errorText: this.validationText(this.passwordError),
            onValueChange: (value: string) => {
              this.password = value;
              this.passwordError = ValidationError.None;
            }
          })

          if (this.mode === AuthMode.Register) {
            Row().height(Dimens.GAP_MD)
            AppTextField({
              label: AppStrings.text(TextId.ConfirmPassword, this.language()),
              value: this.confirmation,
              placeholder: AppStrings.text(TextId.ConfirmPasswordPlaceholder, this.language()),
              password: true,
              maxLength: 32,
              errorText: this.validationText(this.confirmationError),
              onValueChange: (value: string) => {
                this.confirmation = value;
                this.confirmationError = ValidationError.None;
              }
            })
          }

          if (this.mode === AuthMode.Login) {
            Row() {
              Toggle({ type: ToggleType.Switch, isOn: this.remember })
                .selectedColor(this.scheme().accent)
                .onChange((isOn: boolean) => this.remember = isOn)
              Text(AppStrings.text(TextId.RememberMe, this.language()))
                .fontSize(Dimens.FONT_SMALL)
                .fontColor(this.scheme().textTertiary)
                .margin({ left: Dimens.GAP_SM })
            }
            .width('100%')
            .margin({ top: Dimens.GAP_SM })
          }

          Text(this.message)
            .width('100%')
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.messageIsError ? this.scheme().danger : this.scheme().success)
            .constraintSize({ minHeight: 20 })
            .margin({ top: Dimens.GAP_SM })

          AppButton({
            label: AppStrings.text(this.mode === AuthMode.Login ? TextId.SignIn : TextId.SignUp, this.language()),
            kind: ButtonKind.Primary,
            loading: this.loading,
            onTap: () => this.submit()
          })

          Row({ space: 4 }) {
            Text(AppStrings.text(this.mode === AuthMode.Login ? TextId.NoAccount : TextId.HaveAccount,
              this.language()))
              .fontSize(Dimens.FONT_SMALL)
              .fontColor(this.scheme().textTertiary)
            Text(AppStrings.text(this.mode === AuthMode.Login ? TextId.SwitchToRegister : TextId.SwitchToLogin,
              this.language()))
              .fontSize(Dimens.FONT_SMALL)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.scheme().accent)
              .onClick(() => this.switchMode())
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .margin({ top: Dimens.GAP_LG })

          Text(AppStrings.text(TextId.DemoHint, this.language()))
            .width('100%')
            .textAlign(TextAlign.Center)
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
            .margin({ top: Dimens.GAP_LG })

          Text(AppStrings.text(TextId.Agreement, this.language()))
            .width('100%')
            .textAlign(TextAlign.Center)
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textDisabled)
            .margin({ top: Dimens.GAP_SM, bottom: Dimens.GAP_MD })
        }
        .width('100%')
        .padding({ left: 24, right: 24 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('82%')
    .padding({ bottom: Dimens.GAP_SM + this.bottomInset })
    .borderRadius({ topLeft: 30, topRight: 30 })
    .backgroundColor(this.scheme().pageBackground)
    .shadow({ radius: 40, color: this.scheme().shadow, offsetX: 0, offsetY: -8 })
  }
}
