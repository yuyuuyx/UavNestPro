/**
 * 表单校验结果。
 *
 * 校验函数返回枚举而非文案，由展示层翻译为文案。
 */
export enum ValidationError {
  None = 0,
  UsernameEmpty,
  UsernameLength,
  UsernameFormat,
  PasswordEmpty,
  PasswordTooShort,
  PasswordTooLong,
  PasswordContainsSpace,
  ConfirmationEmpty,
  ConfirmationMismatch
}

/** 账号与密码规则校验。 */
export class Validators {
  private static readonly USERNAME_MIN_LENGTH: number = 2;
  private static readonly USERNAME_MAX_LENGTH: number = 20;
  private static readonly PASSWORD_MIN_LENGTH: number = 6;
  private static readonly PASSWORD_MAX_LENGTH: number = 32;

  /**
   * 校验用户名：2-20 位字母、数字、下划线或中文。
   *
   * @param value 原始输入
   * @returns 校验结果
   */
  static username(value: string): ValidationError {
    const trimmed: string = value.trim();
    if (trimmed.length === 0) {
      return ValidationError.UsernameEmpty;
    }
    if (trimmed.length < Validators.USERNAME_MIN_LENGTH || trimmed.length > Validators.USERNAME_MAX_LENGTH) {
      return ValidationError.UsernameLength;
    }
    if (!/^[A-Za-z0-9_\u4e00-\u9fa5]+$/.test(trimmed)) {
      return ValidationError.UsernameFormat;
    }
    return ValidationError.None;
  }

  /**
   * 校验密码。
   *
   * @param value 原始输入
   * @param allowSpace 是否允许空格（登录沿用历史账号，注册不允许）
   * @returns 校验结果
   */
  static password(value: string, allowSpace: boolean): ValidationError {
    if (value.length === 0) {
      return ValidationError.PasswordEmpty;
    }
    if (!allowSpace && /\s/.test(value)) {
      return ValidationError.PasswordContainsSpace;
    }
    if (value.length < Validators.PASSWORD_MIN_LENGTH) {
      return ValidationError.PasswordTooShort;
    }
    if (value.length > Validators.PASSWORD_MAX_LENGTH) {
      return ValidationError.PasswordTooLong;
    }
    return ValidationError.None;
  }

  /**
   * 校验确认密码。
   *
   * @param value 确认输入
   * @param password 原密码
   * @returns 校验结果
   */
  static confirmation(value: string, password: string): ValidationError {
    if (value.length === 0) {
      return ValidationError.ConfirmationEmpty;
    }
    if (value !== password) {
      return ValidationError.ConfirmationMismatch;
    }
    return ValidationError.None;
  }

  /**
   * 判断字符串是否为空或仅含空白字符。
   *
   * @param value 输入
   * @returns 是否为空
   */
  static isBlank(value: string): boolean {
    return value.trim().length === 0;
  }
}
