import { AuthError, AuthResult } from '../../model/Auth';
import { Validators, ValidationError } from '../../common/Validators';
import { Dimens } from '../../theme/Dimens';
import { AppMaterial } from '../../common/AppMaterial';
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
  /** 底部手势区高度，由窗口层统一发布。 */
  @StorageProp('safeAreaBottom') bottomInset: number = 0;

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

  private validationText(error: ValidationError): string {
    if (error === ValidationError.UsernameEmpty) {
      return '请输入用户名';
    }
    if (error === ValidationError.UsernameLength) {
      return '用户名长度应为 3-20 个字符';
    }
    if (error === ValidationError.UsernameFormat) {
      return '用户名仅支持字母、数字和下划线';
    }
    if (error === ValidationError.PasswordEmpty) {
      return '请输入密码';
    }
    if (error === ValidationError.PasswordTooShort) {
      return '密码长度不能少于 6 位';
    }
    if (error === ValidationError.PasswordTooLong) {
      return '密码长度不能超过 32 位';
    }
    if (error === ValidationError.PasswordContainsSpace) {
      return '密码不能包含空格';
    }
    if (error === ValidationError.ConfirmationEmpty) {
      return '请再次输入密码';
    }
    if (error === ValidationError.ConfirmationMismatch) {
      return '两次输入的密码不一致';
    }
    return '';
  }

  private authMessage(result: AuthResult): string {
    if (result.error === AuthError.Locked) {
      return '密码错误次数过多，已临时锁定，请 ' + result.lockSeconds.toString() + ' 秒后再试';
    }
    if (result.error === AuthError.UserNotFound) {
      return '账号不存在，请检查用户名或先注册';
    }
    if (result.error === AuthError.WrongPassword) {
      if (result.attemptsLeft > 0) {
        return '账号或密码不正确，还可尝试 ' + result.attemptsLeft.toString() + ' 次';
      }
      return '账号或密码不正确，请重试';
    }
    if (result.error === AuthError.UsernameTaken) {
      return '用户名已被占用';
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
      this.message = '注册成功，请使用新账号登录';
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
          Text('无人机机巢管控系统')
            .fontSize(Dimens.FONT_BODY)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.scheme().textPrimary)
          Text('环境监测 · 远程管控')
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
            Text(this.mode === AuthMode.Login ? '登录' : '注册')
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

          Text(this.mode === AuthMode.Login ? '登录后即可管理机巢与接收告警' : '创建普通用户账号，加入管控平台')
            .width('100%')
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.scheme().textTertiary)
            .margin({ top: 6, bottom: Dimens.GAP_LG })

          AppTextField({
            label: '账号',
            value: this.username,
            placeholder: '请输入账号',
            maxLength: 20,
            errorText: this.validationText(this.usernameError),
            onValueChange: (value: string) => {
              this.username = value;
              this.usernameError = ValidationError.None;
            }
          })

          Row().height(Dimens.GAP_MD)

          AppTextField({
            label: '密码',
            value: this.password,
            placeholder: this.mode === AuthMode.Login ? '请输入密码' : '密码（6-32 位，不含空格）',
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
              label: '确认密码',
              value: this.confirmation,
              placeholder: '请再次输入密码',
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
              Text('记住登录状态')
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
            label: this.mode === AuthMode.Login ? '登 录' : '注 册',
            kind: ButtonKind.Primary,
            loading: this.loading,
            onTap: () => this.submit()
          })

          Row({ space: 4 }) {
            Text(this.mode === AuthMode.Login ? '还没有账号？' : '已有账号？')
              .fontSize(Dimens.FONT_SMALL)
              .fontColor(this.scheme().textTertiary)
            Text(this.mode === AuthMode.Login ? '立即注册' : '去登录')
              .fontSize(Dimens.FONT_SMALL)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.scheme().accent)
              .onClick(() => this.switchMode())
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .margin({ top: Dimens.GAP_LG })

          Text('演示账号：admin / 123456 · user / 123456')
            .width('100%')
            .textAlign(TextAlign.Center)
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
            .margin({ top: Dimens.GAP_LG })

          Text('登录即代表同意《用户协议》与《隐私政策》')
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
    .systemMaterial(AppMaterial.panel())
    .shadow({ radius: 40, color: this.scheme().shadow, offsetX: 0, offsetY: -8 })
  }
}
