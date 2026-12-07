import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { emitter } from '@kit.BasicServicesKit';
import { window } from '@kit.ArkUI';
import { AppConstants } from '../common/AppConstants';
import { Logger } from '../common/Logger';
import { WindowStyler } from '../common/WindowStyler';
import { AppRepository } from '../data/AppRepository';
import { ThemeMode } from '../theme/AppTheme';

/**
 * 应用入口 Ability。
 *
 * 在加载页面前完成仓库初始化，保证首屏数据已就绪；同时负责跟随系统深浅色。
 */
export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    Logger.info('EntryAbility.onCreate');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    this.prepare(windowStage);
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
    emitter.emit({ eventId: AppConstants.EVENT_SYSTEM_THEME_CHANGED });
  }

  onWindowStageDestroy(): void {
    Logger.info('EntryAbility.onWindowStageDestroy');
  }

  onForeground(): void {
    Logger.info('EntryAbility.onForeground');
  }

  onBackground(): void {
    Logger.info('EntryAbility.onBackground');
  }

  onDestroy(): void {
    Logger.info('EntryAbility.onDestroy');
  }

  private async prepare(windowStage: window.WindowStage): Promise<void> {
    const repository: AppRepository = AppRepository.getInstance();
    try {
      await repository.initialize(this.context);
    } catch (error) {
      Logger.error('Failed to initialize repository', error);
    }
    this.followSystemColorMode(repository);
    this.loadIndex(windowStage, repository.getThemeMode());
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

  private loadIndex(windowStage: window.WindowStage, mode: ThemeMode): void {
    windowStage.loadContent('pages/Index', (error) => {
      if (error.code) {
        Logger.error('Failed to load entry page: ' + JSON.stringify(error));
        return;
      }
      Logger.info('Entry page loaded.');
      try {
        const mainWindow: window.Window = windowStage.getMainWindowSync();
        WindowStyler.apply(mainWindow, mode === ThemeMode.Dark);
      } catch (exception) {
        Logger.error('Failed to apply window style', exception);
      }
    });
  }
}
