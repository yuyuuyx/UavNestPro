import { uiMaterial } from '@kit.ArkUI';
import { Logger } from './Logger';

/**
 * 系统沉浸材质配置（API 26）。
 *
 * 统一管理登录面板、添加机巢面板、账号弹窗、菜单与系统对话框的材质参数：
 * - 材质等级随设备算力（getGlobalMaterialLevel）自适应；
 * - 高/中算力设备开启交互形变（interactive）与光感反馈（lightEffect）；
 * - 设备不支持沉浸材质时返回 Material.empty，调用方保留原有实色背景与阴影。
 */
export class AppMaterial {
  /** 光感反馈颜色：轻微的高光，跟随按压位置移动。 */
  private static readonly LIGHT_COLOR: string = '#66FFFFFF';
  private static supported: boolean | undefined = undefined;
  private static level: uiMaterial.MaterialLevel = uiMaterial.MaterialLevel.GENTLE;
  private static panelMaterial: uiMaterial.Material | undefined = undefined;
  private static overlayMaterial: uiMaterial.Material | undefined = undefined;
  private static dialogMaterial: uiMaterial.Material | undefined = undefined;

  /**
   * 是否支持沉浸材质。
   *
   * @returns true 表示 systemMaterial 会生效
   */
  static isSupported(): boolean {
    if (AppMaterial.supported === undefined) {
      try {
        AppMaterial.supported = uiMaterial.isImmersiveMaterialSupported();
        AppMaterial.level = uiMaterial.getGlobalMaterialLevel();
      } catch (error) {
        Logger.warn('Immersive material is unavailable, keep solid surfaces');
        AppMaterial.supported = false;
      }
      Logger.info('Immersive material supported=' + AppMaterial.supported.toString() +
        ', level=' + AppMaterial.level.toString());
    }
    return AppMaterial.supported;
  }

  /**
   * 浮层面板材质：登录、添加机巢、编辑账号等大面板。
   *
   * @returns 沉浸材质；不支持时为空材质
   */
  static panel(): uiMaterial.Material {
    if (AppMaterial.panelMaterial === undefined) {
      AppMaterial.panelMaterial = AppMaterial.build(uiMaterial.ImmersiveStyle.REGULAR, true);
    }
    return AppMaterial.panelMaterial;
  }

  /**
   * 菜单 / 小控件材质：更薄，保留背后的内容纹理。
   *
   * @returns 沉浸材质；不支持时为空材质
   */
  static overlay(): uiMaterial.Material {
    if (AppMaterial.overlayMaterial === undefined) {
      AppMaterial.overlayMaterial = AppMaterial.build(uiMaterial.ImmersiveStyle.THIN, true);
    }
    return AppMaterial.overlayMaterial;
  }

  /**
   * 系统对话框材质：不开启交互形变，避免对话框容器被按压变形。
   *
   * @returns 沉浸材质；不支持时为空材质
   */
  static dialog(): uiMaterial.Material {
    if (AppMaterial.dialogMaterial === undefined) {
      AppMaterial.dialogMaterial = AppMaterial.build(uiMaterial.ImmersiveStyle.REGULAR, false);
    }
    return AppMaterial.dialogMaterial;
  }

  /**
   * 按设备算力构建材质。
   *
   * @param style 材质厚度
   * @param interactive 是否允许交互形变
   * @returns 沉浸材质；不支持时为空材质
   */
  private static build(style: uiMaterial.ImmersiveStyle, interactive: boolean): uiMaterial.Material {
    if (!AppMaterial.isSupported()) {
      return uiMaterial.Material.empty;
    }
    // 低算力设备关闭交互形变，优先保证滑动与动画帧率
    const allowInteractive: boolean = interactive && AppMaterial.level !== uiMaterial.MaterialLevel.SMOOTH;
    return new uiMaterial.ImmersiveMaterial({
      style: style,
      colorInvert: false,
      applyShadow: true,
      interactive: allowInteractive,
      lightEffect: { color: AppMaterial.LIGHT_COLOR }
    });
  }
}
