import { window } from '@kit.ArkUI';
import { Logger } from './Logger';

/**
 * 沉浸式窗口样式。
 *
 * 内容延伸到状态栏与底部导航条，系统栏保持透明，并按明暗主题调整图标颜色。
 */
export class WindowStyler {
  /**
   * 应用沉浸式样式。
   *
   * @param mainWindow 主窗口
   * @param dark 是否深色模式
   */
  static apply(mainWindow: window.Window, dark: boolean): void {
    mainWindow.setWindowLayoutFullScreen(true).catch((error: Object) => {
      Logger.error('Failed to enable full-screen layout', error);
    });
    const properties: window.SystemBarProperties = {
      statusBarColor: '#00000000',
      navigationBarColor: '#00000000',
      statusBarContentColor: dark ? '#FFFFFF' : '#000000',
      navigationBarContentColor: dark ? '#FFFFFF' : '#000000'
    };
    mainWindow.setWindowSystemBarProperties(properties).catch((error: Object) => {
      Logger.error('Failed to set system bar properties', error);
    });
  }

  /**
   * 设置窗口底色，避免启动瞬间闪白。
   *
   * @param mainWindow 主窗口
   * @param color 颜色值
   */
  static setBackground(mainWindow: window.Window, color: string): void {
    try {
      mainWindow.setWindowBackgroundColor(color);
    } catch (error) {
      Logger.error('Failed to set window background', error);
    }
  }
}
