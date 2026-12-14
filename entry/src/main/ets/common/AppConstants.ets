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
  static readonly KEY_SAFE_START: string = 'safeStart';
  static readonly KEY_ALERT_THRESHOLDS: string = 'alertThresholds';
  /** 地图页常用机巢 ID。 */
  static readonly KEY_FAVORITES: string = 'favoriteNests';
  static readonly KEY_THEME: string = 'theme';
  static readonly KEY_THEME_MANUAL: string = 'themeManual';
  static readonly KEY_NOTIFICATIONS: string = 'notifications';
  static readonly KEY_FAILED_ATTEMPTS: string = 'failedAttempts';
  static readonly KEY_LOCK_UNTIL: string = 'lockUntil';
  /** 设备接入配置。 */
  static readonly KEY_LINK_HOST: string = 'linkHost';
  static readonly KEY_LINK_PORT: string = 'linkPort';
  static readonly KEY_LINK_USER: string = 'linkUser';
  static readonly KEY_LINK_PASS: string = 'linkPass';
  static readonly KEY_LINK_DEVICE: string = 'linkDevice';
  static readonly KEY_LINK_AUTO: string = 'linkAuto';

  /** 告警最多保留条数。 */
  static readonly MAX_ALERT_COUNT: number = 200;

  /** 01 开发板 24 小时环境历史（30 分钟一个采样桶）。 */
  static readonly KEY_HISTORY_LINKED: string = 'historyLinked';
  static readonly HISTORY_BUCKET_MS: number = 30 * 60 * 1000;
  static readonly HISTORY_WINDOW_MS: number = 24 * 60 * 60 * 1000;
  static readonly HISTORY_MAX_POINTS: number = 49;

  /** 同一设备同类型告警的合并窗口：60 秒内只记一条。 */
  static readonly ALERT_DEDUPE_WINDOW_MS: number = 60000;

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

  /** 当前版本号。 */
  static readonly APP_VERSION: string = 'v6.6';

  /** 越界坐标判断。 */
  static readonly MIN_LONGITUDE: number = -180;
  static readonly MAX_LONGITUDE: number = 180;
  static readonly MIN_LATITUDE: number = -90;
  static readonly MAX_LATITUDE: number = 90;
}
