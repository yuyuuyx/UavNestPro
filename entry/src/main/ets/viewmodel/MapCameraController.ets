/** 定位结果。 */
export enum LocateResult {
  /** 已成功定位并把相机移到当前位置。 */
  Success = 'success',
  /** 用户拒绝或未授予定位权限。 */
  Denied = 'denied',
  /** 权限已授予，但读取定位失败（定位服务关闭、超时等）。 */
  Failed = 'failed'
}

/**
 * 地图相机操作句柄。
 *
 * 高德地图的 AMap 实例由地图组件内部持有，页面上的定位 / 复位 / 缩放按钮通过本句柄回调，
 * 避免把原生地图实例暴露到页面层。地图未就绪时 {@link MapCameraController.ready}
 * 为 false，调用方回退到示意地图的提示文案。
 */
export class MapCameraController {
  /** 地图是否已就绪。 */
  ready: boolean = false;

  /** 放大一级。 */
  zoomIn: () => void = () => {
  };

  /** 缩小一级。 */
  zoomOut: () => void = () => {
  };

  /** 缩放到全部机巢范围。 */
  recenter: () => void = () => {
  };

  /** 筛选结果更新后，把相机自适应到当前全部可见机巢。 */
  fitAll: () => void = () => {
  };

  /** 相机定位到指定机巢。 */
  focus: (nestId: string) => void = () => {
  };

  /** 定位到设备当前位置。 */
  locate: () => void = () => {
  };

  /** 地图销毁后复位，避免页面继续调用已失效的原生实例。 */
  reset(): void {
    this.ready = false;
    this.zoomIn = () => {
    };
    this.zoomOut = () => {
    };
    this.recenter = () => {
    };
    this.fitAll = () => {
    };
    this.focus = () => {
    };
    this.locate = () => {
    };
  }
}