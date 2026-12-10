import { deviceInfo } from '@kit.BasicServicesKit';
import { hdsMaterial } from '@kit.UIDesignKit';
import { Logger } from './Logger';

/**
 * 设备能力探测。
 *
 * 悬浮页签栏依赖 HDS 组件能力、系统沉浸光感材质与设备形态：
 * - 手机 / 平板才启用悬浮样式（TV 上 HdsTabs 不生效）；
 * - 系统未发布材质清单（空数组）时按平台默认能力处理；
 * - 明确不支持 IMMERSIVE 材质时回退普通 Tabs。
 */
export class DeviceCapabilities {
  /** HDS Tabs 的系统能力名。 */
  private static readonly HDS_TABS_SYSCAP: string = 'SystemCapability.UIDesign.HDSComponent.Core';
  /** barFloatingStyle 的起始 API 版本。 */
  private static readonly FLOATING_MIN_API: number = 23;

  /**
   * 是否支持 HDS 悬浮页签 + 系统沉浸光感材质。
   *
   * @returns true 表示可以使用 HdsTabs.barFloatingStyle
   */
  static supportsFloatingTabBar(): boolean {
    if (!canIUse(DeviceCapabilities.HDS_TABS_SYSCAP)) {
      Logger.info('HDS tab bar unavailable: syscap missing');
      return false;
    }
    if (deviceInfo.sdkApiVersion < DeviceCapabilities.FLOATING_MIN_API) {
      Logger.info('HDS floating tab bar unavailable: api ' + deviceInfo.sdkApiVersion.toString());
      return false;
    }
    const deviceType: string = deviceInfo.deviceType;
    if (deviceType !== 'phone' && deviceType !== 'tablet') {
      Logger.info('HDS floating tab bar unavailable on device type: ' + deviceType);
      return false;
    }
    try {
      const types: hdsMaterial.MaterialType[] = hdsMaterial.getSystemMaterialTypes();
      if (types.length === 0) {
        // 部分设备不发布材质清单，手机 / 平板按系统默认沉浸材质能力处理
        return true;
      }
      const supported: boolean = types.indexOf(hdsMaterial.MaterialType.IMMERSIVE) >= 0;
      Logger.info('HDS immersive material supported=' + supported.toString());
      return supported;
    } catch (error) {
      Logger.warn('Failed to query HDS material types, fall back to plain Tabs');
      return false;
    }
  }
}
