import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { AppConstants } from '../common/AppConstants';
import { Logger } from '../common/Logger';

/**
 * Preferences 轻量封装。
 *
 * 统一处理异常与日志，业务层不需要关心存储 API 的细节。
 */
export class PreferencesStore {
  private store: preferences.Preferences | null = null;

  /**
   * 打开 Preferences 数据库。
   *
   * @param context 应用上下文
   */
  async open(context: common.UIAbilityContext): Promise<void> {
    try {
      this.store = await preferences.getPreferences(context, { name: AppConstants.PREFERENCES_NAME });
    } catch (error) {
      this.store = null;
      Logger.error('Failed to open preferences', error);
    }
  }

  /**
   * 读取字符串。
   *
   * @param key 键名
   * @param fallback 默认值
   * @returns 字符串值
   */
  getString(key: string, fallback: string): string {
    if (this.store === null) {
      return fallback;
    }
    try {
      const value: preferences.ValueType = this.store.getSync(key, fallback);
      return typeof value === 'string' ? value : fallback;
    } catch (error) {
      Logger.error('Failed to read preference: ' + key, error);
      return fallback;
    }
  }

  /**
   * 读取数字。
   *
   * @param key 键名
   * @param fallback 默认值
   * @returns 数字值
   */
  getNumber(key: string, fallback: number): number {
    if (this.store === null) {
      return fallback;
    }
    try {
      const value: preferences.ValueType = this.store.getSync(key, fallback);
      return typeof value === 'number' ? value : fallback;
    } catch (error) {
      Logger.error('Failed to read preference: ' + key, error);
      return fallback;
    }
  }

  /**
   * 读取布尔值。
   *
   * @param key 键名
   * @param fallback 默认值
   * @returns 布尔值
   */
  getBoolean(key: string, fallback: boolean): boolean {
    if (this.store === null) {
      return fallback;
    }
    try {
      const value: preferences.ValueType = this.store.getSync(key, fallback);
      return typeof value === 'boolean' ? value : fallback;
    } catch (error) {
      Logger.error('Failed to read preference: ' + key, error);
      return fallback;
    }
  }

  /**
   * 写入字符串。
   *
   * @param key 键名
   * @param value 值
   */
  putString(key: string, value: string): void {
    this.put(key, value);
  }

  /**
   * 写入数字。
   *
   * @param key 键名
   * @param value 值
   */
  putNumber(key: string, value: number): void {
    this.put(key, value);
  }

  /**
   * 写入布尔值。
   *
   * @param key 键名
   * @param value 值
   */
  putBoolean(key: string, value: boolean): void {
    this.put(key, value);
  }

  /**
   * 删除键。
   *
   * @param key 键名
   */
  remove(key: string): void {
    if (this.store === null) {
      return;
    }
    try {
      this.store.deleteSync(key);
      this.flush();
    } catch (error) {
      Logger.error('Failed to remove preference: ' + key, error);
    }
  }

  private put(key: string, value: preferences.ValueType): void {
    if (this.store === null) {
      return;
    }
    try {
      this.store.putSync(key, value);
      this.flush();
    } catch (error) {
      Logger.error('Failed to write preference: ' + key, error);
    }
  }

  private flush(): void {
    if (this.store === null) {
      return;
    }
    this.store.flush().catch((error: Object) => {
      Logger.error('Failed to flush preferences', error);
    });
  }
}
