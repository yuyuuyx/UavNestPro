import { AuthError, AuthResult } from '../../model/Auth';
import { Validators, ValidationError } from '../../common/Validators';
import { Dimens } from '../../theme/Dimens';
import { AppMaterial } from '../../common/AppMaterial';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { AppButton, ButtonKind } from '../../components/AppButton';
import { AppIconButton } from '../../components/AppIconButton';
import { FloatingTextField } from '../../components/FloatingTextField';

/** 登录面板模式。 */
enum AuthMode {
  Landing = 0,
  Login = 1,
  Register = 2
}

/** 登录 / 注册面板：平板居中弹窗，手机底部弹出。 */
@Component
export struct LoginSheet {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  /** 底部手势区高度，由窗口层统一发布。 */
  @StorageProp('safeAreaBottom') bottomInset: number = 0;
  /** 平板端是否使用居中弹窗。 */
  @Prop centered: boolean = false;

  onLogin: (username: string, password: string, remember: boolean) => AuthResult =
    (username: string, password: string, remember: boolean): AuthResult => AuthResult.success();
  onRegister: (username: string, password: string) => AuthResult =
    (username: string, password: string): AuthResult => AuthResult.success();
  onClose: () => void = () => {
  };

  @State private mode: AuthMode = AuthMode.Landing;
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
      return '用户名长度应为 2-20 个字符';
    }
    if (error === ValidationError.UsernameFormat) {
      return '用户名仅支持字母、数字、下划线或中文';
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

  private openMode(mode: AuthMode): void {
    this.mode = mode;
    this.message = '';
    this.usernameError = ValidationError.None;
    this.passwordError = ValidationError.None;
    this.confirmationError = ValidationError.None;
  }

  private submit(): void {
    if (this.mode === AuthMode.Landing) {
      return;
    }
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
    this.openMode(this.mode === AuthMode.Login ? AuthMode.Register : AuthMode.Login);
  }

  /** 密码强度仅作提示，不参与校验。 */
  private strengthScore(): number {
    if (this.password.length === 0) {
      return 0;
    }
    let score: number = 1;
    if (this.password.length >= 8) {
      score += 1;
    }
    let hasLetter: boolean = false;
    let hasDigit: boolean = false;
    let hasSymbol: boolean = false;
    for (let i: number = 0; i < this.password.length; i++) {
      const code: number = this.password.charCodeAt(i);
      if ((code >= 65 && code <= 90) || (code >= 97 && code <= 122)) {
        hasLetter = true;
      } else if (code >= 48 && code <= 57) {
        hasDigit = true;
      } else {
        hasSymbol = true;
      }
    }
    if (hasLetter && hasDigit) {
      score += 1;
    }
    if (hasSymbol) {
      score += 1;
    }
    return Math.min(4, score);
  }

  private strengthText(): string {
    const score: number = this.strengthScore();
    if (score <= 1) {
      return '弱';
    }
    if (score === 2) {
      return '一般';
    }
    if (score === 3) {
      return '较强';
    }
    return '强';
  }

  private strengthColor(): string {
    const score: number = this.strengthScore();
    if (score <= 1) {
      return this.scheme().danger;
    }
    if (score === 2) {
      return this.scheme().warning;
    }
    return this.scheme().success;
  }

  /** 初始页：只展示登录与注册入口。 */
  @Builder
  private landing() {
    Column() {
      Image($r('app.media.startIcon'))
        .width(72)
        .height(72)
        .borderRadius(20)
        .draggable(false)
        .shadow({ radius: 18, color: this.scheme().shadow, offsetX: 0, offsetY: 8 })
      Text('无人机机巢管控系统')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textPrimary)
        .margin({ top: 20 })
      Text('环境监测 · 远程管控')
        .fontSize(Dimens.FONT_SMALL)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: 8 })
      AppButton({
        label: '登 录',
        kind: ButtonKind.Primary,
        onTap: () => this.openMode(AuthMode.Login)
      })
        .margin({ top: 36 })
      AppButton({
        label: '注 册',
        kind: ButtonKind.Secondary,
        onTap: () => this.openMode(AuthMode.Register)
      })
        .margin({ top: Dimens.GAP_MD })
      Text('演示账号：admin / 123456 · user / 123456')
        .width('100%')
        .textAlign(TextAlign.Center)
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: 24 })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding({ left: 24, right: 24, bottom: 8 })
  }

  /** 登录 / 注册表单。 */
  @Builder
  private authForm() {
    Column() {
        Row({ space: 8 }) {
          AppIconButton({
            symbol: $r('sys.symbol.chevron_left'),
            buttonSize: 32,
            iconSize: Dimens.FONT_BODY,
            onTap: () => this.openMode(AuthMode.Landing)
          })
          Text(this.mode === AuthMode.Login ? '登录' : '注册')
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
          Blank()
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .margin({ bottom: Dimens.GAP_LG })

        FloatingTextField({
          label: '账号',
          value: this.username,
          maxLength: 20,
          errorText: this.validationText(this.usernameError),
          onValueChange: (value: string) => {
            this.username = value;
            this.usernameError = ValidationError.None;
          }
        })

        Row().height(Dimens.GAP_MD)

        FloatingTextField({
          label: '密码',
          value: this.password,
          password: true,
          maxLength: 32,
          errorText: this.validationText(this.passwordError),
          onValueChange: (value: string) => {
            this.password = value;
            this.passwordError = ValidationError.None;
          }
        })

        if (this.mode === AuthMode.Register) {
          Row({ space: 6 }) {
            ForEach([0, 1, 2, 3], (index: number) => {
              Row()
                .height(4)
                .layoutWeight(1)
                .borderRadius(2)
                .backgroundColor(this.password.length > 0 && index < this.strengthScore() ?
                  this.strengthColor() : this.scheme().divider)
            }, (index: number) => 'strength_' + index.toString())
            Text(this.password.length > 0 ? this.strengthText() : '')
              .fontSize(Dimens.FONT_CAPTION)
              .fontColor(this.strengthColor())
              .width(30)
          }
          .width('100%')
          .height(16)
          .padding({ left: 18, right: 18 })
          .alignItems(VerticalAlign.Center)

          FloatingTextField({
            label: '确认密码',
            value: this.confirmation,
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

        Text('登录即代表同意《用户协议》与《隐私政策》')
          .width('100%')
          .textAlign(TextAlign.Center)
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textDisabled)
          .margin({ top: Dimens.GAP_SM, bottom: Dimens.GAP_MD })
      }
      .width('100%')
      .padding({ left: 24, right: 24 })
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding({ left: 24, right: 24, bottom: 8 })
  }

  build() {
    Column() {
      if (!this.centered) {
        Row()
          .width(36)
          .height(4)
          .borderRadius(2)
          .backgroundColor(this.scheme().border)
          .margin({ top: 10, bottom: Dimens.GAP_MD })
      } else {
        Row()
          .height(Dimens.GAP_MD)
      }

      Row() {
        Row({ space: Dimens.GAP_MD }) {
          Image($r('app.media.startIcon'))
            .width(34)
            .height(34)
            .borderRadius(9)
            .draggable(false)
          Column() {
            Text('无人机机巢管控系统')
              .fontSize(Dimens.FONT_SMALL)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.scheme().textPrimary)
            Text('环境监测 · 远程管控')
              .fontSize(10)
              .fontColor(this.scheme().textTertiary)
              .margin({ top: 2 })
          }
          .alignItems(HorizontalAlign.Start)
        }
        Blank()
        AppIconButton({
          symbol: $r('sys.symbol.xmark'),
          buttonSize: 32,
          iconSize: Dimens.FONT_BODY,
          onTap: () => this.onClose()
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ bottom: Dimens.GAP_MD })

      if (this.mode === AuthMode.Landing) {
        this.landing()
      } else {
        this.authForm()
      }
    }
    .width(this.centered ? 500 : '100%')
    .height(this.centered ? 560 : '82%')
    .padding({ left: 20, right: 20, bottom: this.centered ? Dimens.GAP_MD : Dimens.GAP_SM + this.bottomInset })
    .borderRadius(this.centered ? 24 : 30)
    .backgroundColor(this.scheme().pageBackground)
    .systemMaterial(AppMaterial.panel())
    .shadow({ radius: 40, color: this.scheme().shadow, offsetX: 0, offsetY: this.centered ? 12 : -8 })
    .clip(true)
  }
}