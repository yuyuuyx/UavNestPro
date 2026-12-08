/**
 * 高德地图 SDK 配置。
 *
 * 接入步骤：
 * 1. 进入高德开放平台控制台（https://console.amap.com/dev/key/app）创建应用，
 *    添加 Key 时服务平台选择「HarmonyOS」；
 * 2. AppID 填写「应用包名_签名指纹」，包名取 AppScope/app.json5 中的 bundleName，
 *    签名指纹需与 HAP 的签名证书一致（未签名 HAP 无法通过鉴权）；
 * 3. 把申请到的 Key 填入 {@link AmapConfig.API_KEY}。
 *
 * Key 为空时地图页自动回退到内置示意地图，其余功能不受影响。
 * 高德地图 SDK 仅随包提供 arm64-v8a 原生库，需在真机（phone / tablet）运行，
 * Previewer 与 x86 模拟器不支持地图渲染。
 */
export class AmapConfig {
  /** 高德开放平台「HarmonyOS」平台 Key；留空表示使用内置示意地图。 */
  static readonly API_KEY: string = '81903553a320cf58a7b2fbba6818eebe';

  /** 是否已配置 Key，决定地图页是否启用高德地图。 */
  static isConfigured(): boolean {
    return AmapConfig.API_KEY.trim().length > 0;
  }

  /** 没有任何机巢时的默认中心点（北京），避免地图落在海洋。 */
  static readonly DEFAULT_LATITUDE: number = 39.90923;
  static readonly DEFAULT_LONGITUDE: number = 116.397428;

  /** 无标记时的默认缩放级别。 */
  static readonly DEFAULT_ZOOM: number = 11;

  /** 只有一个机巢时的缩放级别。 */
  static readonly FOCUS_ZOOM: number = 14;

  /** 点击「定位」按钮时的缩放级别。 */
  static readonly LOCATE_ZOOM: number = 16;

  /** 相机适配全部机巢时的屏幕边距（vp）。 */
  static readonly BOUNDS_PADDING_VP: number = 56;

  /** 标记图标的绘制尺寸（vp）。 */
  static readonly MARKER_SIZE_VP: number = 20;
}