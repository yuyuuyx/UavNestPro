/**
 * 窗口安全区（沉浸式避让区）公共定义。
 *
 * 窗口层负责读取状态栏、底部手势区与挖孔区尺寸，统一换算成 vp 后写入 AppStorage；
 * 公共容器（PageScaffold）与各页面通过 @StorageProp 订阅这些键，避免逐层透传。
 */
export class SafeAreaKeys {
  /** 顶部避让高度：状态栏与挖孔区取大者，单位 vp。 */
  static readonly TOP: string = 'safeAreaTop';
  /** 底部避让高度：导航栏与手势指示条取大者，单位 vp。 */
  static readonly BOTTOM: string = 'safeAreaBottom';
  /** 左侧避让宽度（横屏挖孔），单位 vp。 */
  static readonly LEFT: string = 'safeAreaLeft';
  /** 右侧避让宽度（横屏挖孔），单位 vp。 */
  static readonly RIGHT: string = 'safeAreaRight';
  /** 挖孔区顶部高度，单位 vp；需要贴着状态栏做特殊排版的页面单独使用。 */
  static readonly CUTOUT_TOP: string = 'safeAreaCutoutTop';
  /** 挖孔区底部高度，单位 vp。 */
  static readonly CUTOUT_BOTTOM: string = 'safeAreaCutoutBottom';
}

/**
 * 一帧窗口避让尺寸，单位为 px。
 *
 * 只在窗口层内部流转，对外统一发布为 vp。
 */
export class WindowInsets {
  /** 顶部避让（状态栏 / 挖孔取大者）。 */
  top: number = 0;
  /** 底部避让（导航栏 / 手势指示条取大者）。 */
  bottom: number = 0;
  /** 左侧避让（横屏挖孔）。 */
  left: number = 0;
  /** 右侧避让（横屏挖孔）。 */
  right: number = 0;
  /** 挖孔区顶部高度。 */
  cutoutTop: number = 0;
  /** 挖孔区底部高度。 */
  cutoutBottom: number = 0;
}
