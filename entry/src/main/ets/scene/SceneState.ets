/**
 * 机巢三维演示的动画状态机。
 *
 * 参考产品演示的做法：界面只下发「意图」（开舱 / 关舱 / 起飞 / 降落 / 充电 / 急停），
 * 这里用指数缓动把当前值平滑逼近目标值，渲染层每帧读取当前值。
 * 真实项目中这些目标值应由 MQTT 遥测驱动，本工程由本地指令模拟。
 */

/** 演示阶段。 */
export enum ScenePhase {
  /** 无动作，等待指令。 */
  Idle = 0,
  /** 开盖并升起升降台。 */
  TakingOff = 1,
  /** 悬停。 */
  Flying = 2,
  /** 下降中。 */
  Landing = 3,
  /** 收回升降台并合盖。 */
  Retracting = 4,
  /** 仅合盖：先收回升降台，避免舱盖与平台相撞。 */
  Closing = 5
}

/** 三维演示状态机。 */
export class NestSceneState {
  /** 升降台最低位（米）。 */
  static readonly PLATFORM_LOW: number = 0.52;
  /** 升降台最高位（米）。 */
  static readonly PLATFORM_HIGH: number = 1.30;
  /** 舱盖单侧滑移行程（米）。 */
  static readonly HATCH_SHIFT: number = 0.68;
  /** 舱盖合拢时的中心高度（米）。 */
  static readonly PANEL_Y: number = 1.205;
  /** 无人机相对升降台的停放高度（米）。 */
  static readonly DRONE_LIFT: number = 0.168;
  /** 巡航悬停高度（米）。 */
  static readonly CRUISE_ALTITUDE: number = 0.75;

  /** 舱盖开合进度 0~1。 */
  hatch: number = 0;
  /** 舱盖目标进度。 */
  hatchTarget: number = 0;

  /** 升降台行程 0~1。 */
  platform: number = 0;
  /** 升降台目标行程。 */
  platformTarget: number = 0;

  /** 无人机离台高度（米）。 */
  altitude: number = 0;
  /** 无人机目标高度（米）。 */
  altitudeTarget: number = 0;

  /** 螺旋桨转速 0~1。 */
  spin: number = 0;
  /** 螺旋桨累计转角（弧度）。 */
  rotorAngle: number = 0;
  /** 机体朝向（弧度）。 */
  droneYaw: number = 0;

  /** 当前阶段。 */
  phase: ScenePhase = ScenePhase.Idle;

  /**
   * 是否已经执行过本地指令。
   *
   * 本地指令（开舱 / 关舱 / 起飞 / 降落）之后，遥测里的旧舱盖状态不再反向
   * 驱动模型自动关舱，避免降落刚落地就被下一次数据同步合盖；关舱必须由
   * 用户单独下发「关舱」指令。
   */
  private locallyControlled: boolean = false;

  /** 状态文案，供 HUD 显示。 */
  statusText: string = '舱盖已关闭 · 无人机待机';

  /** 累计运行时长（秒），用于轻微起伏等周期动画。 */
  elapsed: number = 0;

  /** 是否处于充电状态（由页面数据同步）。 */
  charging: boolean = false;

  /** 机巢是否离线：离线时状态灯熄灭。 */
  offline: boolean = false;

  /** 机巢当前是否处于告警状态：告警时状态灯红色。 */
  alert: boolean = false;

  /** 急停报警：冻结动作、状态灯转红色闪烁，直到下一条指令。 */
  alarm: boolean = false;

  /** 状态灯呼吸值 0~1，急停时闪得更快。 */
  pulse: number = 0;

  /** 相机环绕角（弧度）。 */
  yaw: number = 0.62;
  /** 相机俯仰角（弧度）。 */
  pitch: number = 0.38;
  /** 相机距离（米）。 */
  distance: number = 9.8;
  /** 无操作时是否缓慢自转。 */
  autoRotate: boolean = true;

  /** 自由落体速度（米/秒），急停断力后使用。 */
  private fallSpeed: number = 0;

  /**
   * 推进一帧。
   *
   * @param dt 距上一帧的秒数
   */
  step(dt: number): void {
    const delta: number = Math.max(0, Math.min(0.1, dt));
    this.elapsed += delta;
    this.advancePhase();

    // 急停：舱盖与升降台钉在当前姿态，无人机失去升力后自由落体砸到平台上
    if (this.alarm) {
      this.hatchTarget = this.hatch;
      this.platformTarget = this.platform;
      this.altitudeTarget = this.altitude;
    }
    const pulseRate: number = this.alarm ? 9 : (this.charging ? 4 : 2.2);
    this.pulse = 0.5 + 0.5 * Math.sin(this.elapsed * pulseRate);

    this.hatch = NestSceneState.approach(this.hatch, this.hatchTarget, 2.8, delta);
    // 升降台先动：无人机在空中时按台面位移补偿相对高度，保证它的世界高度不变，
    // 也就是「收舱时飞机原地悬停」，不会被台面一起带下去
    const platformBefore: number = NestSceneState.PLATFORM_LOW +
      (NestSceneState.PLATFORM_HIGH - NestSceneState.PLATFORM_LOW) * this.platform;
    this.platform = NestSceneState.approach(this.platform, this.platformTarget, 2.0, delta);
    const platformAfter: number = NestSceneState.PLATFORM_LOW +
      (NestSceneState.PLATFORM_HIGH - NestSceneState.PLATFORM_LOW) * this.platform;
    if (this.altitude > 0.03 && platformAfter !== platformBefore) {
      const shift: number = platformBefore - platformAfter;
      this.altitude = Math.max(0, this.altitude + shift);
      this.altitudeTarget = Math.max(0, this.altitudeTarget + shift);
    }
    this.altitude = NestSceneState.approach(this.altitude, this.altitudeTarget, 2.2, delta);
    if (this.alarm && this.altitude > 0) {
      this.fallSpeed += 8.5 * delta;
      this.altitude = Math.max(0, this.altitude - this.fallSpeed * delta);
      this.altitudeTarget = this.altitude;
      if (this.altitude <= 0) {
        this.altitude = 0;
        this.fallSpeed = 0;
      }
    }
    const spinTarget: number = this.alarm ? 0 :
      (this.altitude > 0.05 || this.altitudeTarget > 0.05 ? 1 : 0);
    this.spin = NestSceneState.approach(this.spin, spinTarget, 5.0, delta);
    this.rotorAngle += this.spin * delta * 26;
    if (this.altitude > 0.1) {
      this.droneYaw += delta * 0.35;
    }
    if (this.autoRotate) {
      this.yaw += delta * 0.16;
    }
    this.statusText = this.describe();
  }

  /** 开舱：滑盖打开并把升降台升到舱口。 */
  requestOpen(): void {
    this.clearAlarm();
    this.locallyControlled = true;
    this.phase = ScenePhase.Idle;
    this.hatchTarget = 1;
    this.platformTarget = 1;
  }

  /** 关舱：收回升降台再合盖。飞机在空中时只收舱，飞机保持原地悬停。 */
  requestClose(): void {
    this.clearAlarm();
    this.locallyControlled = true;
    this.phase = ScenePhase.Closing;
    if (this.altitude < 0.05) {
      // 停在台面上：跟着升降台一起落回舱内
      this.altitudeTarget = 0;
    }
    this.platformTarget = 0;
  }

  /** 起飞：开盖、升台，平台就位后爬升到巡航高度。 */
  requestTakeoff(): void {
    this.clearAlarm();
    this.locallyControlled = true;
    this.phase = ScenePhase.TakingOff;
    this.hatchTarget = 1;
    this.platformTarget = 1;
  }

  /** 降落：飞机在空中就先开盖升台再下降；已经落地时不做任何动作，避免误触关舱。 */
  requestLand(): void {
    this.clearAlarm();
    if (this.altitude < 0.03) {
      this.phase = ScenePhase.Idle;
      return;
    }
    this.locallyControlled = true;
    this.phase = ScenePhase.Landing;
    this.hatchTarget = 1;
    this.platformTarget = 1;
  }

  /** 开始充电：状态灯转为琥珀色呼吸。 */
  requestCharge(): void {
    this.clearAlarm();
    this.charging = true;
  }

  /** 停止充电：状态灯回到待机色；作为新的操作指令同时解除急停锁定。 */
  requestStopCharge(): void {
    this.clearAlarm();
    this.charging = false;
  }

  /** 急停：动力中断，状态灯红色快闪，无人机失去升力直接砸到平台上。 */
  requestStop(): void {
    this.alarm = true;
    this.fallSpeed = 0;
    this.phase = ScenePhase.Idle;
  }

  /**
   * 当前状态灯颜色。
   *
   * @returns #RRGGBB
   */
  signalHex(): string {
    if (this.offline) {
      // 离线灯熄灭：用接近机身的深灰，不再发绿光
      return '#2A2E35';
    }
    if (this.alarm || this.alert) {
      return '#EF4444';
    }
    if (this.charging) {
      return '#F59E0B';
    }
    if (this.altitude > 0.05) {
      return '#2563EB';
    }
    return '#16A34A';
  }

  /**
   * 同步链路与告警状态，只影响状态灯颜色，不打断起飞 / 降落动画。
   *
   * @param offline 机巢是否离线
   * @param alert 机巢是否告警
   */
  setLinkState(offline: boolean, alert: boolean): void {
    this.offline = offline;
    this.alert = alert;
  }

  /**
   * 用机巢数据校准场景（例如遥测刷新、换了一台机巢）。
   *
   * 有指令序列在跑时不动，避免把动画打断。
   *
   * @param lidOpen 舱盖是否开启
   * @param charging 是否充电中
   */
  syncFrom(lidOpen: boolean, charging: boolean): void {
    this.charging = charging;
    if (this.alarm) {
      // 急停期间不接受数据校准，保持迫降姿态，直到下一条指令解除
      return;
    }
    if (this.phase !== ScenePhase.Idle) {
      return;
    }
    if (lidOpen) {
      // 开盖即升起升降台，把无人机托到舱口，符合现场「开舱待起飞」的姿态
      this.hatchTarget = 1;
      this.platformTarget = 1;
      return;
    }
    if (this.locallyControlled) {
      // 本地指令之后不根据迟到的舱盖遥测自动合盖，等用户单独点「关舱」
      return;
    }
    if (this.altitude > 0.03) {
      return;
    }
    this.altitudeTarget = 0;
    if (this.platform > 0.06) {
      this.phase = ScenePhase.Closing;
      this.platformTarget = 0;
      return;
    }
    this.hatchTarget = 0;
    this.platformTarget = 0;
  }

  /**
   * 是否处于飞行（含起降过程）。
   *
   * @returns 是否可降落
   */
  isAirborne(): boolean {
    return this.altitude > 0.05 || this.altitudeTarget > 0.05;
  }

  /** 解除急停并清空落体速度。 */
  private clearAlarm(): void {
    this.alarm = false;
    this.fallSpeed = 0;
  }

  /** 推进阶段的自动衔接。 */
  private advancePhase(): void {
    if (this.phase === ScenePhase.TakingOff) {
      this.hatchTarget = 1;
      this.platformTarget = 1;
      if (this.platform > 0.94) {
        this.altitudeTarget = NestSceneState.CRUISE_ALTITUDE;
        this.phase = ScenePhase.Flying;
      }
      return;
    }
    if (this.phase === ScenePhase.Flying) {
      this.altitudeTarget = NestSceneState.CRUISE_ALTITUDE;
      return;
    }
    if (this.phase === ScenePhase.Landing) {
      // 先开盖、升台，等台面到位再下降，避免飞机对着关闭的舱盖落地
      this.hatchTarget = 1;
      this.platformTarget = 1;
      if (this.platform > 0.94) {
        this.altitudeTarget = 0;
        if (this.altitude < 0.02) {
          // 落地后保持开盖、升台姿态，由用户单独点「关舱」再收舱合盖
          this.phase = ScenePhase.Idle;
        }
      }
      return;
    }
    if (this.phase === ScenePhase.Retracting) {
      this.platformTarget = 0;
      if (this.platform < 0.04) {
        this.hatchTarget = 0;
        this.phase = ScenePhase.Idle;
      }
      return;
    }
    if (this.phase === ScenePhase.Closing) {
      // 只收舱：舱盖合上时悬停中的飞机不受影响
      this.platformTarget = 0;
      if (this.platform < 0.05) {
        this.hatchTarget = 0;
        if (this.hatch < 0.04) {
          this.phase = ScenePhase.Idle;
        }
      }
    }
  }

  /**
   * 展示用高度：以升降台最低位为基准，台面升降时数值保持不变，避免读数跳动。
   *
   * @returns 高度（米）
   */
  private displayAltitude(): number {
    return this.altitude +
      (NestSceneState.PLATFORM_HIGH - NestSceneState.PLATFORM_LOW) * this.platform;
  }

  /**
   * 生成状态文案。
   *
   * @returns 文案
   */
  private describe(): string {
    if (this.alarm) {
      return this.altitude > 0.02 ? '急停 · 无人机坠落中' : '急停 · 动力中断，无人机已迫降';
    }
    if (this.altitude > 0.06) {
      const height: string = this.displayAltitude().toFixed(2);
      if (this.phase === ScenePhase.Closing) {
        return '悬停中 · 舱盖回收 · 高度 ' + height + ' m';
      }
      if (this.altitudeTarget < this.altitude - 0.05) {
        return '降落中 · 高度 ' + height + ' m';
      }
      if (this.altitudeTarget > this.altitude + 0.05) {
        return '爬升中 · 高度 ' + height + ' m';
      }
      return '悬停中 · 高度 ' + height + ' m';
    }
    if (this.phase === ScenePhase.Landing || this.phase === ScenePhase.Retracting) {
      return '降落中 · 升降台回收';
    }
    if (this.phase === ScenePhase.Closing) {
      return '收舱中 · 升降台回收';
    }
    if (this.phase === ScenePhase.TakingOff) {
      return '起飞准备 · 升降台升起';
    }
    if (this.hatch > 0.96) {
      return '舱盖已开启 · 升降台' + (this.platform > 0.9 ? '已升起' : '待升起');
    }
    if (this.hatch < 0.04) {
      return this.charging ? '充电中 · 无人机待机' : '舱盖已关闭 · 无人机待机';
    }
    return this.hatchTarget > this.hatch ? '舱盖开启中 · 静音滑轨' : '舱盖关闭中 · 静音滑轨';
  }

  /**
   * 指数缓动逼近。
   *
   * @param value 当前值
   * @param target 目标值
   * @param rate 收敛速率
   * @param dt 时间步长
   * @returns 新值
   */
  private static approach(value: number, target: number, rate: number, dt: number): number {
    const next: number = value + (target - value) * (1 - Math.exp(-rate * dt));
    if (Math.abs(target - next) < 0.0005) {
      return target;
    }
    return next;
  }
}