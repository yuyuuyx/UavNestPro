import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { emitter } from '@kit.BasicServicesKit';
import { window } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import { MapsInitializer } from '@amap/amap_lbs_map3d';
import { AMapPrivacyAgreeStatus, AMapPrivacyInfoStatus, AMapPrivacyShowStatus } from '@amap/amap_lbs_common';
import { AmapConfig } from '../common/AmapConfig';
import { AppConstants } from '../common/AppConstants';
import { Logger } from '../common/Logger';
import { WindowChrome } from '../common/WindowChrome';
import { AppRepository } from '../data/AppRepository';
import { schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';

/**
 * 应用入口 Ability。
 *
 * 在加载页面前完成仓库初始化与沉浸式窗口配置，保证首屏数据与安全区都已就绪；
 * 同时负责跟随系统深浅色，并在窗口销毁时解除避让区监听。
 */
export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    Logger.info('EntryAbility.onCreate');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    this.applyEarlyWindowBackground(windowStage);
    this.prepare(windowStage);
  }

  /**
   * 在加载页面之前先把窗口底色设置成持久化的主题色。
   *
   * 系统启动页只能跟随系统深浅色，无法读取应用内手动设置的主题；这里同步读取
   * Preferences，让隐藏系统启动页后的窗口首帧即为应用主题色，避免深色模式白屏、
   * 浅色模式深色闪屏。
   *
   * @param windowStage 窗口舞台
   */
  private applyEarlyWindowBackground(windowStage: window.WindowStage): void {
    let attempts: number = 0;
    const apply: () => void = (): void => {
      attempts += 1;
      try {
        const mainWindow: window.Window = windowStage.getMainWindowSync();
        const store: preferences.Preferences = preferences.getPreferencesSync(this.context,
          { name: AppConstants.PREFERENCES_NAME });
        const raw: string = store.getSync(AppConstants.KEY_THEME, ThemeMode.Light) as string;
        const mode: ThemeMode = themeModeOf(raw);
        mainWindow.setWindowBackgroundColor(schemeOf(mode).pageBackground);
        Logger.info('Early window background applied, mode=' + mode);
      } catch (error) {
        // 窗口刚创建时可能尚未就绪（1300002），在首帧前短暂重试
        if (attempts < 40) {
          setTimeout(apply, 8);
        } else {
          Logger.error('Failed to apply early window background', error);
        }
      }
    };
    apply();
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    const repository: AppRepository = AppRepository.getInstance();
    if (repository.isThemeManuallySet()) {
      return;
    }
    const colorMode: ConfigurationConstant.ColorMode | undefined = newConfig.colorMode;
    if (colorMode === undefined || colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET) {
      return;
    }
    const mode: ThemeMode = colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK ?
      ThemeMode.Dark : ThemeMode.Light;
    repository.setThemeMode(mode, false);
    WindowChrome.getInstance().updateTheme(mode === ThemeMode.Dark, schemeOf(mode).pageBackground);
    emitter.emit({ eventId: AppConstants.EVENT_SYSTEM_THEME_CHANGED });
  }

  onWindowStageDestroy(): void {
    Logger.info('EntryAbility.onWindowStageDestroy');
    // 窗口即将销毁：解除 avoidAreaChange / windowSizeChange 监听，避免野回调
    WindowChrome.getInstance().detach();
  }

  onForeground(): void {
    Logger.info('EntryAbility.onForeground');
  }

  onBackground(): void {
    Logger.info('EntryAbility.onBackground');
  }

  onDestroy(): void {
    Logger.info('EntryAbility.onDestroy');
    WindowChrome.getInstance().detach();
  }

  private async prepare(windowStage: window.WindowStage): Promise<void> {
    const repository: AppRepository = AppRepository.getInstance();
    try {
      await repository.initialize(this.context);
    } catch (error) {
      Logger.error('Failed to initialize repository', error);
    }
    this.prepareAmap();
    this.followSystemColorMode(repository);
    const mode: ThemeMode = repository.getThemeMode();
    this.attachWindowChrome(windowStage, mode);
    this.loadIndex(windowStage);
  }

  /**
   * 初始化高德地图 SDK。
   *
   * Key 为空时直接跳过，地图页回退到内置示意地图，不会加载任何高德资源。
   * 高德要求隐私合规接口必须在 MapViewManager 实例化（地图页首次渲染）之前调用；
   * 当前版本未实现独立的隐私弹窗，配置 Key 即视为已同意高德隐私政策，
   * 正式产品必须先弹出隐私弹窗、取得用户同意后再调用 updatePrivacyAgree。
   */
  private prepareAmap(): void {
    if (!AmapConfig.isConfigured()) {
      Logger.info('AMap key is absent, the map falls back to the schematic view.');
      return;
    }
    try {
      MapsInitializer.updatePrivacyShow(AMapPrivacyShowStatus.DidShow, AMapPrivacyInfoStatus.DidContain, this.context);
      MapsInitializer.updatePrivacyAgree(AMapPrivacyAgreeStatus.DidAgree, this.context);
      MapsInitializer.setApiKey(AmapConfig.API_KEY);
      MapsInitializer.initialize(this.context);
      Logger.info('AMap SDK initialized: ' + MapsInitializer.getVersion());
    } catch (error) {
      Logger.error('Failed to initialize AMap SDK', error);
    }
  }

  private followSystemColorMode(repository: AppRepository): void {
    if (repository.isThemeManuallySet()) {
      return;
    }
    const colorMode: ConfigurationConstant.ColorMode | undefined = this.context.config.colorMode;
    if (colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK) {
      repository.setThemeMode(ThemeMode.Dark, false);
    } else if (colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT) {
      repository.setThemeMode(ThemeMode.Light, false);
    }
  }

  /**
   * 在加载页面前绑定主窗口：开启沉浸式布局并注册避让区监听。
   *
   * 此时 UIContext 可能尚未就绪，窗口层会先用屏幕密度换算安全区，
   * 页面加载完成后再刷新一次，避免首帧标题栏跳到系统栏下面。
   *
   * @param windowStage 窗口舞台
   * @param mode 当前主题
   */
  private attachWindowChrome(windowStage: window.WindowStage, mode: ThemeMode): void {
    try {
      const mainWindow: window.Window = windowStage.getMainWindowSync();
      WindowChrome.getInstance().attach(mainWindow, mode === ThemeMode.Dark, schemeOf(mode).pageBackground);
    } catch (error) {
      Logger.error('Failed to attach immersive window chrome', error);
    }
  }

  private loadIndex(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (error) => {
      if (error.code) {
        Logger.error('Failed to load entry page: ' + JSON.stringify(error));
        return;
      }
      Logger.info('Entry page loaded.');
      // 页面就绪后补一次刷新：改用 UIContext 的 px2vp 口径重算安全区
      WindowChrome.getInstance().refresh();
    });
  }
}
