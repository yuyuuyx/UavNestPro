import { display, window } from '@kit.ArkUI';
import { Logger } from './Logger';
import { SafeAreaKeys, WindowInsets } from './SafeArea';

/**
 * 沉浸式窗口控制。
 *
 * 统一负责三件事：
 * 1. 让窗口内容延伸到状态栏与底部手势区背后（全屏布局 + 透明系统栏）；
 * 2. 读取状态栏、手势区、挖孔区尺寸，换算成 vp 后发布到 AppStorage；
 * 3. 监听窗口避让区变化，并在窗口销毁时解除监听。
 *
 * 系统栏前景色跟随页面底色亮度变化：浅色页面用深色图标，深色页面用浅色图标；
 * 全屏遮罩（登录 / 弹窗）打开时临时切到浅色图标，保证蒙层上的时间与电量可读。
 */
export class WindowChrome {
  private static readonly instance: WindowChrome = new WindowChrome();
  /** 透明系统栏，让页面底色透出。 */
  private static readonly TRANSPARENT: string = '#00000000';
  /** 浅色背景上的深色系统栏前景。 */
  private static readonly DARK_CONTENT: string = '#000000';
  /** 深色背景上的浅色系统栏前景。 */
  private static readonly LIGHT_CONTENT: string = '#FFFFFF';
  /** 无法解析页面底色时的兜底浅色。 */
  private static readonly FALLBACK_LIGHT_BACKGROUND: string = '#FFFFFF';
  /** 无法解析页面底色时的兜底深色。 */
  private static readonly FALLBACK_DARK_BACKGROUND: string = '#000000';

  private mainWindow: window.Window | null = null;
  private uiContext: UIContext | null = null;
  private avoidHandler: ((options: window.AvoidAreaOptions) => void) | null = null;
  private resizeHandler: ((size: window.Size) => void) | null = null;
  private dark: boolean = false;
  private pageBackground: string = '';
  private dimmed: boolean = false;
  private bound: boolean = false;

  /**
   * 取全局单例。
   *
   * @returns 窗口控制实例
   */
  static getInstance(): WindowChrome {
    return WindowChrome.instance;
  }

  /**
   * 绑定主窗口并应用沉浸式配置。
   *
   * 重复绑定会先解绑旧窗口，避免 avoidAreaChange 监听叠加。
   *
   * @param mainWindow 主窗口
   * @param dark 是否深色模式
   * @param pageBackground 当前页面底色
   */
  attach(mainWindow: window.Window, dark: boolean, pageBackground: string): void {
    if (this.bound) {
      this.detach();
    }
    this.mainWindow = mainWindow;
    this.dark = dark;
    this.pageBackground = pageBackground;
    this.dimmed = false;
    this.uiContext = null;
    try {
      this.uiContext = mainWindow.getUIContext();
    } catch (error) {
      // 页面尚未加载完成时 UIContext 可能不可用，改用屏幕密度换算，加载完成后再刷新
      Logger.warn('UIContext is unavailable before content loaded, fall back to display density');
    }
    this.registerEvents(mainWindow);
    this.bound = true;
    this.applyLayout(mainWindow);
    this.applySystemBars();
    this.applyWindowBackground();
    this.refreshInsets();
  }

  /**
   * 解绑主窗口：移除避让区与尺寸监听。
   *
   * 窗口销毁（onWindowStageDestroy / onDestroy）时必须调用。
   */
  detach(): void {
    const mainWindow: window.Window | null = this.mainWindow;
    const avoidHandler: ((options: window.AvoidAreaOptions) => void) | null = this.avoidHandler;
    const resizeHandler: ((size: window.Size) => void) | null = this.resizeHandler;
    this.bound = false;
    this.mainWindow = null;
    this.uiContext = null;
    this.avoidHandler = null;
    this.resizeHandler = null;
    if (mainWindow === null) {
      return;
    }
    try {
      if (avoidHandler !== null) {
        mainWindow.off('avoidAreaChange', avoidHandler);
      }
      if (resizeHandler !== null) {
        mainWindow.off('windowSizeChange', resizeHandler);
      }
    } catch (error) {
      Logger.error('Failed to remove window inset listeners', error);
    }
  }

  /**
   * 更新深浅色与页面底色，并立即刷新系统栏前景。
   *
   * @param dark 是否深色模式
   * @param pageBackground 当前页面底色
   */
  updateTheme(dark: boolean, pageBackground: string): void {
    this.dark = dark;
    this.pageBackground = pageBackground;
    this.applySystemBars();
    this.applyWindowBackground();
  }

  /**
   * 全屏遮罩显隐。
   *
   * 遮罩会压暗页面底色，此时系统栏改用浅色前景，避免深色图标看不清。
   *
   * @param dimmed 是否存在全屏遮罩
   */
  setDimmed(dimmed: boolean): void {
    if (this.dimmed === dimmed) {
      return;
    }
    this.dimmed = dimmed;
    this.applySystemBars();
  }

  /**
   * 重新读取避让区并刷新系统栏。
   *
   * 页面加载完成、窗口尺寸变化、页面重新可见时调用。
   */
  refresh(): void {
    const mainWindow: window.Window | null = this.mainWindow;
    if (mainWindow === null) {
      return;
    }
    if (this.uiContext === null) {
      try {
        this.uiContext = mainWindow.getUIContext();
      } catch (error) {
        Logger.warn('UIContext is still unavailable, keep display density conversion');
      }
    }
    this.applySystemBars();
    this.applyWindowBackground();
    this.refreshInsets();
  }

  /**
   * 读取并发布安全区尺寸。
   */
  refreshInsets(): void {
    const mainWindow: window.Window | null = this.mainWindow;
    if (mainWindow === null) {
      return;
    }
    const systemArea: window.AvoidArea | null = this.readAvoidArea(mainWindow, window.AvoidAreaType.TYPE_SYSTEM);
    const cutoutArea: window.AvoidArea | null = this.readAvoidArea(mainWindow, window.AvoidAreaType.TYPE_CUTOUT);
    const indicatorArea: window.AvoidArea | null =
      this.readAvoidArea(mainWindow, window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);

    const insets: WindowInsets = new WindowInsets();
    if (systemArea !== null) {
      insets.top = systemArea.topRect.height;
      insets.bottom = systemArea.bottomRect.height;
      insets.left = systemArea.leftRect.width;
      insets.right = systemArea.rightRect.width;
    }
    if (cutoutArea !== null) {
      insets.cutoutTop = cutoutArea.topRect.height;
      insets.cutoutBottom = cutoutArea.bottomRect.height;
      insets.top = Math.max(insets.top, insets.cutoutTop);
      insets.bottom = Math.max(insets.bottom, insets.cutoutBottom);
      insets.left = Math.max(insets.left, cutoutArea.leftRect.width);
      insets.right = Math.max(insets.right, cutoutArea.rightRect.width);
    }
    if (indicatorArea !== null) {
      insets.bottom = Math.max(insets.bottom, indicatorArea.bottomRect.height);
    }

    this.publish(SafeAreaKeys.TOP, insets.top);
    this.publish(SafeAreaKeys.BOTTOM, insets.bottom);
    this.publish(SafeAreaKeys.LEFT, insets.left);
    this.publish(SafeAreaKeys.RIGHT, insets.right);
    this.publish(SafeAreaKeys.CUTOUT_TOP, insets.cutoutTop);
    this.publish(SafeAreaKeys.CUTOUT_BOTTOM, insets.cutoutBottom);
  }

  /**
   * 注册窗口监听。
   *
   * @param mainWindow 主窗口
   */
  private registerEvents(mainWindow: window.Window): void {
    const avoidHandler: (options: window.AvoidAreaOptions) => void =
      (options: window.AvoidAreaOptions): void => {
        this.onAvoidAreaChange(options);
      };
    const resizeHandler: (size: window.Size) => void = (size: window.Size): void => {
      this.refreshInsets();
    };
    this.avoidHandler = avoidHandler;
    this.resizeHandler = resizeHandler;
    try {
      mainWindow.on('avoidAreaChange', avoidHandler);
      mainWindow.on('windowSizeChange', resizeHandler);
    } catch (error) {
      Logger.error('Failed to register window inset listeners', error);
    }
  }

  /**
   * 避让区变化：状态栏、手势区、挖孔、键盘任一变化都会刷新。
   *
   * @param options 变化的避让区
   */
  private onAvoidAreaChange(options: window.AvoidAreaOptions): void {
    Logger.info('avoidAreaChange: type=' + options.type.toString() + ', visible=' + options.area.visible.toString());
    this.refreshInsets();
  }

  /**
   * 开启全屏布局。
   *
   * @param mainWindow 主窗口
   */
  private applyLayout(mainWindow: window.Window): void {
    mainWindow.setWindowLayoutFullScreen(true).then(() => {
      // 全屏布局生效后避让区的数值才准确，这里补读一次
      this.applySystemBars();
      this.refreshInsets();
    }).catch((error: Object) => {
      Logger.error('Failed to enable immersive window layout', error);
    });
  }

  /**
   * 设置透明系统栏与前景色，并保持状态栏、手势指示条可见。
   */
  private applySystemBars(): void {
    const mainWindow: window.Window | null = this.mainWindow;
    if (mainWindow === null) {
      return;
    }
    const contentColor: string = this.contentColor();
    const properties: window.SystemBarProperties = {
      statusBarColor: WindowChrome.TRANSPARENT,
      navigationBarColor: WindowChrome.TRANSPARENT,
      statusBarContentColor: contentColor,
      navigationBarContentColor: contentColor
    };
    mainWindow.setWindowSystemBarProperties(properties).catch((error: Object) => {
      Logger.error('Failed to set system bar properties', error);
    });
    // 状态栏常驻；手势指示条在部分设备/三键模式下不支持，失败不影响主流程
    this.keepSystemBarVisible(mainWindow, 'status');
    this.keepSystemBarVisible(mainWindow, 'navigationIndicator');
  }

  /**
   * 保持指定系统栏可见。
   *
   * @param mainWindow 主窗口
   * @param bar 系统栏名称
   */
  private keepSystemBarVisible(mainWindow: window.Window, bar: window.SpecificSystemBar): void {
    mainWindow.setSpecificSystemBarEnabled(bar, true).catch((error: Object) => {
      Logger.warn('System bar is not available on this device: ' + bar);
    });
  }

  /**
   * 同步窗口底色，避免启动或切页瞬间露出白底。
   */
  private applyWindowBackground(): void {
    const mainWindow: window.Window | null = this.mainWindow;
    if (mainWindow === null || this.pageBackground.length === 0) {
      return;
    }
    try {
      mainWindow.setWindowBackgroundColor(this.pageBackground);
    } catch (error) {
      Logger.error('Failed to set window background', error);
    }
  }

  /**
   * 按页面底色亮度选择系统栏前景色。
   *
   * @returns 前景色
   */
  private contentColor(): string {
    if (this.dimmed) {
      return WindowChrome.LIGHT_CONTENT;
    }
    const background: string = this.pageBackground.length > 0 ? this.pageBackground :
      (this.dark ? WindowChrome.FALLBACK_DARK_BACKGROUND : WindowChrome.FALLBACK_LIGHT_BACKGROUND);
    if (background.length === 7 && background.charAt(0) === '#') {
      const red: number = Number.parseInt(background.substring(1, 3), 16);
      const green: number = Number.parseInt(background.substring(3, 5), 16);
      const blue: number = Number.parseInt(background.substring(5, 7), 16);
      if (!Number.isNaN(red) && !Number.isNaN(green) && !Number.isNaN(blue)) {
        const luminance: number = 0.299 * red + 0.587 * green + 0.114 * blue;
        return luminance >= 128 ? WindowChrome.DARK_CONTENT : WindowChrome.LIGHT_CONTENT;
      }
    }
    // 非 #RRGGBB 形式（如半透明色）按主题兜底
    return this.dark ? WindowChrome.LIGHT_CONTENT : WindowChrome.DARK_CONTENT;
  }

  /**
   * 读取单个避让区。
   *
   * @param mainWindow 主窗口
   * @param type 避让区类型
   * @returns 避让区；读取失败返回 null
   */
  private readAvoidArea(mainWindow: window.Window, type: window.AvoidAreaType): window.AvoidArea | null {
    try {
      return mainWindow.getWindowAvoidArea(type);
    } catch (error) {
      Logger.error('Failed to read avoid area: ' + type.toString(), error);
      return null;
    }
  }

  /**
   * 把 px 换算成 vp 后写入 AppStorage。
   *
   * @param key AppStorage 键
   * @param px 像素值
   */
  private publish(key: string, px: number): void {
    const value: number = this.toVp(px);
    const current: number | undefined = AppStorage.get<number>(key);
    if (current === value) {
      return;
    }
    AppStorage.setOrCreate<number>(key, value);
  }

  /**
   * px 转 vp。
   *
   * 优先使用 UI 上下文的换算（与布局单位一致），页面未就绪时退化为屏幕密度换算。
   *
   * @param px 像素值
   * @returns vp 值，向上取整避免避让不足
   */
  private toVp(px: number): number {
    if (px <= 0) {
      return 0;
    }
    let vp: number = 0;
    if (this.uiContext !== null) {
      vp = this.uiContext.px2vp(px);
    } else {
      vp = px / this.displayDensity();
    }
    return Math.ceil(vp);
  }

  /**
   * 屏幕密度。
   *
   * @returns 每 vp 包含的 px 数
   */
  private displayDensity(): number {
    try {
      const current: display.Display = display.getDefaultDisplaySync();
      if (current.densityPixels > 0) {
        return current.densityPixels;
      }
    } catch (error) {
      Logger.error('Failed to read display density', error);
    }
    return 1;
  }
}
