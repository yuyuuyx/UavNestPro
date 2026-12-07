import { AuthError, AuthResult } from '../../model/Auth';
import { Account, UserRole } from '../../model/User';
import { roleText } from '../../common/Formatters';
import { Validators, ValidationError } from '../../common/Validators';
import { AppStrings, Language, languageOf } from '../../localization/AppStrings';
import { TextId } from '../../localization/TextId';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { AppButton, ButtonKind } from '../../components/AppButton';
import { AppTextField } from '../../components/AppTextField';

/** 管理员修改账号弹窗。 */
@Component
export struct EditAccountDialog {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @StorageProp('appLanguage') languageCode: string = Language.Chinese;
  @Prop accountId: string = '';
  @Prop accounts: Account[] = [];
  onCancel: () => void = () => {
  };
  onSave: (username: string, password: string) => AuthResult =
    (username: string, password: string): AuthResult => AuthResult.success();

  @State private username: string = '';
  @State private password: string = '';
  @State private originalUsername: string = '';
  @State private role: UserRole = UserRole.User;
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
      this.message = AppStrings.text(TextId.AuthUsernameTaken, this.language());
    } else if (!result.isSuccess()) {
      this.message = AppStrings.text(TextId.AuthUserNotFound, this.language());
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
        Text(AppStrings.text(TextId.UsersEditTitle, this.language()))
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
        Text(AppStrings.format(TextId.UsersEditHint, this.language(), this.originalUsername,
          roleText(this.role, this.language())))
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textTertiary)
          .margin({ top: 5, bottom: Dimens.GAP_LG })

        AppTextField({
          label: AppStrings.text(TextId.Account, this.language()),
          value: this.username,
          placeholder: AppStrings.text(TextId.AccountPlaceholder, this.language()),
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
          label: AppStrings.text(TextId.Password, this.language()),
          value: this.password,
          placeholder: AppStrings.text(TextId.PasswordPlaceholder, this.language()),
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
              label: AppStrings.text(TextId.Cancel, this.language()),
              kind: ButtonKind.Ghost,
              compact: true,
              onTap: () => this.onCancel()
            })
          }
          .width(96)

          Column() {
            AppButton({
              label: AppStrings.text(TextId.Save, this.language()),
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
      .shadow({ radius: 40, color: this.scheme().shadow, offsetX: 0, offsetY: 18 })
    }
    .width('100%')
    .height('100%')
  }
}
