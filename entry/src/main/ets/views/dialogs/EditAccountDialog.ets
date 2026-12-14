import { AuthError, AuthResult } from '../../model/Auth';
import { Account, UserRole } from '../../model/User';
import { roleText } from '../../common/Formatters';
import { Validators, ValidationError } from '../../common/Validators';
import { Dimens } from '../../theme/Dimens';
import { AppMaterial } from '../../common/AppMaterial';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { AppButton, ButtonKind } from '../../components/AppButton';
import { AppTextField } from '../../components/AppTextField';

/** 管理员修改账号弹窗。 */
@Component
export struct EditAccountDialog {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop accountId: string = '';
  @Prop accounts: Account[] = [];
  onCancel: () => void = () => {
  };
  onSave: (username: string, password: string) => AuthResult =
    (username: string, password: string): AuthResult => AuthResult.success();

  @State private username: string = '';
  @State private password: string = '';
  @State private originalUsername: string = '';
  @State private role: UserRole = UserRole.Visitor;
  @State private usernameError: ValidationError = ValidationError.None;
  @State private passwordError: ValidationError = ValidationError.None;
  @State private message: string = '';

  aboutToAppear(): void {
    for (const account of this.accounts) {
      if (account.id === this.accountId) {
        this.username = account.username;
        this.password = account.password;
        this.originalUsername = account.username;
        this.role = account.role;
        break;
      }
    }
  }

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
    return '';
  }

  private submit(): void {
    this.message = '';
    this.usernameError = Validators.username(this.username);
    this.passwordError = Validators.password(this.password, true);
    if (this.usernameError !== ValidationError.None || this.passwordError !== ValidationError.None) {
      return;
    }
    const result: AuthResult = this.onSave(this.username.trim(), this.password);
    if (result.error === AuthError.UsernameTaken) {
      this.message = '用户名已被占用';
    } else if (!result.isSuccess()) {
      this.message = '账号不存在，请检查用户名或先注册';
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.scheme().scrim)
        .onClick(() => this.onCancel())

      Column() {
        Text('修改账号')
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
        Text('正在修改：' + this.originalUsername + '（' + roleText(this.role) + '）')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textTertiary)
          .margin({ top: 5, bottom: Dimens.GAP_LG })

        AppTextField({
          label: '账号',
          value: this.username,
          placeholder: '请输入账号',
          compact: true,
          maxLength: 20,
          errorText: this.validationText(this.usernameError),
          onValueChange: (value: string) => {
            this.username = value;
            this.usernameError = ValidationError.None;
            this.message = '';
          }
        })

        Row().height(Dimens.GAP_MD)

        AppTextField({
          label: '密码',
          value: this.password,
          placeholder: '请输入密码',
          password: true,
          compact: true,
          maxLength: 32,
          errorText: this.validationText(this.passwordError),
          onValueChange: (value: string) => {
            this.password = value;
            this.passwordError = ValidationError.None;
            this.message = '';
          }
        })

        Text(this.message)
          .width('100%')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().danger)
          .constraintSize({ minHeight: 18 })
          .margin({ top: Dimens.GAP_SM })

        Row({ space: Dimens.GAP_SM }) {
          Blank()
          Column() {
            AppButton({
              label: '取消',
              kind: ButtonKind.Ghost,
              compact: true,
              onTap: () => this.onCancel()
            })
          }
          .width(96)

          Column() {
            AppButton({
              label: '保存',
              kind: ButtonKind.Primary,
              compact: true,
              onTap: () => this.submit()
            })
          }
          .width(120)
        }
        .width('100%')
        .margin({ top: Dimens.GAP_SM })
      }
      .width('86%')
      .constraintSize({ maxWidth: 400 })
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 24, right: 24, top: 22, bottom: 18 })
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .backgroundColor(this.scheme().surface)
      .systemMaterial(AppMaterial.panel())
      .shadow({ radius: 40, color: this.scheme().shadow, offsetX: 0, offsetY: 18 })
    }
    .width('100%')
    .height('100%')
  }
}
