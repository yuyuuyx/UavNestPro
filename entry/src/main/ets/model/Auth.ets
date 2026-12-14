/**
 * 登录结果模型。
 */
export enum AuthError {
  None = 0,
  UserNotFound,
  WrongPassword,
  Locked,
  UsernameTaken,
  Forbidden
}

/** 登录 / 注册结果。 */
export class AuthResult {
  error: AuthError = AuthError.None;
  /** 锁定时剩余秒数。 */
  lockSeconds: number = 0;
  /** 失败后剩余尝试次数。 */
  attemptsLeft: number = 0;

  /**
   * 创建成功结果。
   *
   * @returns 成功结果
   */
  static success(): AuthResult {
    return new AuthResult();
  }

  /**
   * 创建失败结果。
   *
   * @param error 错误类型
   * @param attemptsLeft 剩余尝试次数
   * @param lockSeconds 剩余锁定秒数
   * @returns 失败结果
   */
  static failure(error: AuthError, attemptsLeft: number = 0, lockSeconds: number = 0): AuthResult {
    const result: AuthResult = new AuthResult();
    result.error = error;
    result.attemptsLeft = attemptsLeft;
    result.lockSeconds = lockSeconds;
    return result;
  }

  /**
   * 是否成功。
   *
   * @returns 成功时为 true
   */
  isSuccess(): boolean {
    return this.error === AuthError.None;
  }
}
