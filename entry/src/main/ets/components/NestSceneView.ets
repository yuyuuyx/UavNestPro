import { Logger } from '../common/Logger';
import { LidState } from '../model/Nest';
import { NestSceneModel } from '../scene/SceneModel';
import { ScenePalette } from '../scene/ScenePalette';
import { SceneRenderer } from '../scene/SceneRenderer';
import { NestSceneState } from '../scene/SceneState';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';
import { Dimens } from '../theme/Dimens';
import { NestSceneController } from '../viewmodel/NestSceneController';

/** 目标帧间隔（毫秒），约 24fps。组件 struct 上的 static 字段在运行期不可靠，故用模块常量。 */
const FRAME_INTERVAL_MS: number = 42;

/**
 * 机巢三维白模视图。
 *
 * 上方是 Canvas 实时渲染的整机白模（舱盖、升降台、无人机、螺旋桨都随状态联动），
 * 下方给出当前状态与操作提示。手势：单指拖动旋转、双指捏合缩放。
 *
 * 渲染在 UI 线程按 ~30fps 节流，逐帧只做刚体变换与多边形填充，不依赖任何图形库。
 */
@Component
export struct NestSceneView {
  @StorageProp('themeMode') @Watch('onThemeChanged') themeMode: string = ThemeMode.Light;

  /** 机巢舱盖状态，用于把演示画面与真实数据对齐。 */
  @Prop @Watch('onNestStateChanged') lid: string = LidState.Closed;

  /** 是否充电中，用于状态文案。 */
  @Prop @Watch('onNestStateChanged') charging: boolean = false;

  /** 机巢是否离线：离线时三维模型的状态灯熄灭。 */
  @Prop @Watch('onNestStateChanged') offline: boolean = false;

  /** 机巢是否告警：告警时三维模型的状态灯为红色。 */
  @Prop @Watch('onNestStateChanged') alert: boolean = false;

  /** 没有开发板实时 / 历史数据时，状态文案显示暂无实时数据。 */
  @Prop noData: boolean = false;

  /** 机巢现场照片；点击「现场照片」时覆盖三维画面。 */
  @Prop photo: Resource = $r('app.media.nest_photo_1');

  /** 画布高度（vp）。 */
  @Prop stageHeight: number = 300;

  /** 页面正在滚动时暂停重绘，把 UI 线程让给列表。 */
  @Prop paused: boolean = false;

  /** 自动旋转开关，由页面右上角的开关控制。 */
  @Prop @Watch('onAutoRotateChanged') autoRotate: boolean = true;

  /** 自动旋转被用户手势关闭时回传页面，保证开关状态与画面一致。 */
  onAutoRotateChange: (enabled: boolean) => void = () => {
  };

  /** 操作句柄。 */
  controller: NestSceneController = new NestSceneController();

  @State statusText: string = '舱盖已关闭 · 无人机待机';
  /** 当前是否显示现场照片（替代三维白模）。 */
  @State showPhoto: boolean = false;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private model: NestSceneModel = NestSceneModel.build();
  private renderer: SceneRenderer = new SceneRenderer();
  private state: NestSceneState = new NestSceneState();
  private palette: ScenePalette | null = null;
  private timerId: number = -1;
  private lastTickAt: number = 0;
  private canvasWidth: number = 0;
  private canvasHeight: number = 0;
  private canvasReady: boolean = false;
  private onScreen: boolean = true;
  private dragStartYaw: number = 0;
  private dragStartPitch: number = 0;
  private pinchStartDistance: number = 0;

  aboutToAppear(): void {
    this.renderer.bind(this.model);
    this.applyTheme();
    this.state.autoRotate = this.autoRotate;
    this.state.syncFrom(this.lid === LidState.Open, this.charging);
    this.state.setLinkState(this.offline, this.alert);
    this.statusText = this.state.statusText;
    this.bindController();
    this.lastTickAt = Date.now();
    this.timerId = setInterval(() => this.tick(), FRAME_INTERVAL_MS);
  }

  aboutToDisappear(): void {
    if (this.timerId >= 0) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
    this.canvasReady = false;
    this.controller.reset();
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  /** 按当前主题重建色板。 */
  private applyTheme(): void {
    const scheme: ColorScheme = this.scheme();
    this.palette = ScenePalette.of(themeModeOf(this.themeMode) === ThemeMode.Dark, scheme.accent);
  }

  /** 把页面操作接到状态机。 */
  private bindController(): void {
    this.controller.openHatch = (): void => this.state.requestOpen();
    this.controller.closeHatch = (): void => this.state.requestClose();
    this.controller.takeoff = (): void => this.state.requestTakeoff();
    this.controller.land = (): void => this.state.requestLand();
    this.controller.startCharging = (): void => this.state.requestCharge();
    this.controller.stopCharging = (): void => this.state.requestStopCharge();
    this.controller.emergencyStop = (): void => this.state.requestStop();
    this.controller.resetView = (): void => this.resetCamera();
    this.controller.ready = true;
  }

  onThemeChanged(): void {
    this.applyTheme();
    this.render();
  }

  onNestStateChanged(): void {
    this.state.syncFrom(this.lid === LidState.Open, this.charging);
    this.state.setLinkState(this.offline, this.alert);
  }

  onAutoRotateChanged(): void {
    this.state.autoRotate = this.autoRotate;
  }

  /**
   * 用户开始拖拽 / 缩放时关闭自动旋转，并回传页面同步开关状态。
   */
  private stopAutoRotateByUser(): void {
    if (this.state.autoRotate) {
      this.state.autoRotate = false;
      this.onAutoRotateChange(false);
    }
  }

  /** 每帧推进并重绘。 */
  private tick(): void {
    const now: number = Date.now();
    if (this.paused) {
      // 滚动期间完全让出 UI 线程，恢复时重新计时，避免累积出巨大的时间步
      this.lastTickAt = now;
      return;
    }
    if (!this.onScreen) {
      // 画布被滚出可视区后停止重绘，滑动时不再和列表抢 UI 线程
      this.lastTickAt = now;
      return;
    }
    if (this.showPhoto) {
      // 现场照片覆盖三维画面时停止动画，切回模型时重新计时
      this.lastTickAt = now;
      return;
    }
    // 自限速：系统定时器可能被提高到屏幕刷新率，这里锁死目标帧率
    if (now - this.lastTickAt < FRAME_INTERVAL_MS) {
      return;
    }
    let delta: number = (now - this.lastTickAt) / 1000;
    this.lastTickAt = now;
    if (delta > 0.2) {
      delta = 0.2;
    }
    this.state.step(delta);
    if (this.state.statusText !== this.statusText) {
      this.statusText = this.state.statusText;
    }
    this.render();
  }

  /** 绘制当前帧。 */
  private render(): void {
    if (!this.canvasReady || this.canvasWidth < 2 || this.canvasHeight < 2) {
      return;
    }
    const palette: ScenePalette | null = this.palette;
    if (palette === null) {
      return;
    }
    try {
      this.renderer.render(this.context, this.model, palette, this.state, this.canvasWidth,
        this.canvasHeight);
    } catch (error) {
      Logger.error('Failed to render the nest scene', error);
    }
  }

  /** 恢复默认视角并重新开启自动旋转。 */
  private resetCamera(): void {
    this.showPhoto = false;
    this.state.yaw = 0.62;
    this.state.pitch = 0.38;
    this.state.distance = 9.8;
    this.state.autoRotate = true;
    this.onAutoRotateChange(true);
  }

  build() {
    Column({ space: 0 }) {
      Stack({ alignContent: Alignment.TopStart }) {
        Canvas(this.context)
          .width('100%')
          .height(this.stageHeight)
          .onReady(() => {
            this.canvasReady = true;
            if (this.canvasWidth < 2 || this.canvasHeight < 2) {
              this.canvasWidth = this.context.width;
              this.canvasHeight = this.context.height;
            }
            this.render();
          })
          .onAreaChange((oldValue: Area, newValue: Area) => {
            this.canvasWidth = Number(newValue.width);
            this.canvasHeight = Number(newValue.height);
            this.render();
          })
          .onVisibleAreaChange([0.0, 0.01], (isVisible: boolean, currentRatio: number) => {
            this.onScreen = currentRatio > 0.005;
            if (this.onScreen) {
              this.lastTickAt = Date.now();
            }
          })
          .gesture(
            GestureGroup(GestureMode.Parallel,
              PanGesture({ direction: PanDirection.All, distance: 2 })
                .onActionStart(() => {
                  this.dragStartYaw = this.state.yaw;
                  this.dragStartPitch = this.state.pitch;
                  this.stopAutoRotateByUser();
                })
                .onActionUpdate((event: GestureEvent) => {
                  this.state.yaw = this.dragStartYaw - event.offsetX * 0.012;
                  const pitch: number = this.dragStartPitch + event.offsetY * 0.008;
                  this.state.pitch = Math.max(0.06, Math.min(0.85, pitch));
                }),
              PinchGesture({ fingers: 2 })
                .onActionStart(() => {
                  this.pinchStartDistance = this.state.distance;
                  this.stopAutoRotateByUser();
                })
                .onActionUpdate((event: GestureEvent) => {
                  const scale: number = event.scale <= 0 ? 1 : event.scale;
                  this.state.distance = Math.max(6.4, Math.min(17, this.pinchStartDistance / scale));
                })
            )
          )

        if (this.showPhoto) {
          Image(this.photo)
            .width('100%')
            .height(this.stageHeight)
            .objectFit(ImageFit.Cover)
        }

        Row({ space: 6 }) {
          Text('●')
            .fontSize(8)
            .fontColor(this.scheme().accent)
          Text(this.noData ? '暂无实时数据' : this.statusText)
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .constraintSize({ maxWidth: '82%' })
        .padding({ left: 9, right: 11, top: 6, bottom: 6 })
        .borderRadius(Dimens.RADIUS_PILL)
        .backgroundColor(this.scheme().surfaceElevated)
        .border({ width: 1, color: this.scheme().border })
        .margin({ left: 12, top: 12 })
        .hitTestBehavior(HitTestMode.None)
      }
      .width('100%')
      .height(this.stageHeight)
      .clip(true)

      Row() {
        Text(this.showPhoto ? '现场照片 · 点击切换三维模型' : '拖动旋转 · 双指缩放')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
        Blank()
        Text(this.showPhoto ? '三维模型' : '现场照片')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().accent)
          .padding({ left: 8, right: 2, top: 4, bottom: 4 })
          .onClick(() => {
            this.showPhoto = !this.showPhoto;
          })
      }
      .width('100%')
      .padding({ left: 14, right: 12, top: 6, bottom: 8 })
    }
    .width('100%')
    .backgroundColor(this.scheme().surface)
  }
}