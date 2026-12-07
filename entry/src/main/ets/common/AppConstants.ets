/**
 * 应用级常量。
 *
 * 统一收敛 Preferences 键名、业务阈值与全局事件 ID，避免在业务代码中出现魔法值。
 */
export class AppConstants {
  /** Preferences 数据库名。 */
  static readonly PREFERENCES_NAME: string = 'uav_nest_pro';

  /** Preferences 键名。 */
  static readonly KEY_SESSION: string = 'session';
  static readonly KEY_ACCOUNTS: string = 'accounts';
  static readonly KEY_LOGS: string = 'logs';
  static readonly KEY_NESTS: string = 'nests';
  static readonly KEY_ALERTS: string = 'alerts';
  static readonly KEY_THEME: string = 'theme';
  static readonly KEY_THEME_MANUAL: string = 'themeManual';
  static readonly KEY_LANGUAGE: string = 'language';
  static readonly KEY_NOTIFICATIONS: string = 'notifications';
  static readonly KEY_FAILED_ATTEMPTS: string = 'failedAttempts';
  static readonly KEY_LOCK_UNTIL: string = 'lockUntil';

  /** 日志最多保留条数。 */
  static readonly MAX_LOG_COUNT: number = 200;

  /** 连续登录失败达到该次数后临时锁定。 */
  static readonly MAX_LOGIN_ATTEMPTS: number = 5;

  /** 登录锁定时间：60 秒。 */
  static readonly LOCKOUT_DURATION_MS: number = 60000;

  /** 登录态有效期：12 小时。 */
  static readonly SESSION_DURATION_MS: number = 43200000;

  /** 系统深浅色变化事件。 */
  static readonly EVENT_SYSTEM_THEME_CHANGED: number = 2001;

  /** 演示版本号。 */
  static readonly APP_VERSION: string = 'v2.0.0';

  /** 越界坐标判断。 */
  static readonly MIN_LONGITUDE: number = -180;
  static readonly MAX_LONGITUDE: number = 180;
  static readonly MIN_LATITUDE: number = -90;
  static readonly MAX_LATITUDE: number = 90;
}
