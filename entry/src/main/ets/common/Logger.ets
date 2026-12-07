import { hilog } from '@kit.PerformanceAnalysisKit';

/**
 * 统一日志出口。
 *
 * 使用 hilog 而非 console，保证真机日志可被 DevEco Studio 的 HiLog 面板过滤。
 */
export class Logger {
  private static readonly DOMAIN: number = 0x0000;
  private static readonly TAG: string = 'UavNest';

  /**
   * 记录信息级日志。
   *
   * @param message 日志内容
   */
  static info(message: string): void {
    hilog.info(Logger.DOMAIN, Logger.TAG, '%{public}s', message);
  }

  /**
   * 记录警告级日志。
   *
   * @param message 日志内容
   */
  static warn(message: string): void {
    hilog.warn(Logger.DOMAIN, Logger.TAG, '%{public}s', message);
  }

  /**
   * 记录错误级日志。
   *
   * @param message 日志内容
   * @param error 可选异常对象
   */
  static error(message: string, error?: Object): void {
    const detail: string = error === undefined ? message : message + ' | ' + JSON.stringify(error);
    hilog.error(Logger.DOMAIN, Logger.TAG, '%{public}s', detail);
  }
}
