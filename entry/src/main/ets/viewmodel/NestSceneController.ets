/**
 * 三维白模的操作句柄。
 *
 * 三维视图由组件内部持有，页面上的按钮通过本句柄下发意图（开舱 / 关舱 / 起飞 / 降落 /
 * 充电 / 急停），避免把渲染状态暴露到页面层。视图销毁后 {@link NestSceneController.ready}
 * 为 false，调用方忽略即可。
 */
export class NestSceneController {
  /** 视图是否已就绪。 */
  ready: boolean = false;

  /** 开舱。 */
  openHatch: () => void = () => {
  };

  /** 关舱（同时收回升降台并结束飞行）。 */
  closeHatch: () => void = () => {
  };

  /** 起飞。 */
  takeoff: () => void = () => {
  };

  /** 降落。 */
  land: () => void = () => {
  };

  /** 开始充电（状态灯转琥珀色呼吸）。 */
  startCharging: () => void = () => {
  };

  /** 停止充电。 */
  stopCharging: () => void = () => {
  };

  /** 急停（冻结动作、状态灯红色快闪）。 */
  emergencyStop: () => void = () => {
  };

  /** 复位视角（恢复默认机位并重新开启自动旋转）。 */
  resetView: () => void = () => {
  };

  /** 视图销毁后复位，避免页面继续调用已失效的回调。 */
  reset(): void {
    this.ready = false;
    this.openHatch = () => {
    };
    this.closeHatch = () => {
    };
    this.takeoff = () => {
    };
    this.land = () => {
    };
    this.startCharging = () => {
    };
    this.stopCharging = () => {
    };
    this.emergencyStop = () => {
    };
    this.resetView = () => {
    };
  }
}