import { AnimatorResult } from '@ohos.animator';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';

/**
 * 最近 7 天告警趋势折线图。
 *
 * 浅色网格、渐变面积、圆点折线与星期刻度，视觉与告警中心预览保持一致。
 */
@Component
export struct AlertTrendChart {
  @StorageProp('themeMode') @Watch('redraw') themeMode: string = ThemeMode.Light;
  @Prop @Watch('onDataChanged') values: number[] = [];
  @Prop @Watch('onDataChanged') labels: string[] = [];
  @Prop @Watch('redraw') color: string = '#2563EB';
  @Prop chartHeight: number = 180;
  /** 卡片入场完成令牌，驱动折线扫入。 */
  @Prop @Watch('onPlayTokenChanged') playToken: number = 0;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private chartWidth: number = 0;
  private chartPixelHeight: number = 0;
  private ready: boolean = false;
  private redrawTimer: number = -1;
  private loadTimer: number = -1;
  private loadProgress: number = 0;
  private loadScheduled: boolean = false;
  private loadAnimator: AnimatorResult | undefined = undefined;
  private frameTick: number = 0;

  aboutToDisappear(): void {
    if (this.redrawTimer >= 0) {
      clearTimeout(this.redrawTimer);
      this.redrawTimer = -1;
    }
    if (this.loadAnimator !== undefined) {
      this.loadAnimator.cancel();
      this.loadAnimator = undefined;
    }
    this.loadTimer = -1;
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private onDataChanged(): void {
    this.redraw();
  }

  /**
   * 把 #RRGGBB 颜色转成带透明度的 rgba。
   *
   * @param color 颜色
   * @param alpha 透明度
   * @returns CSS 颜色
   */
  private withAlpha(color: string, alpha: number): string {
    if (color.length === 7 && color.charAt(0) === '#') {
      const red: number = Number.parseInt(color.substring(1, 3), 16);
      const green: number = Number.parseInt(color.substring(3, 5), 16);
      const blue: number = Number.parseInt(color.substring(5, 7), 16);
      return 'rgba(' + red.toString() + ', ' + green.toString() + ', ' + blue.toString() + ', ' +
        alpha.toString() + ')';
    }
    return color;
  }

  /**
   * 取一个能被 3 等分的坐标轴最大值。
   *
   * @param maximum 当前最大值
   * @returns 坐标轴最大值
   */
  private axisMaximum(maximum: number): number {
    return Math.max(3, Math.ceil(maximum / 3) * 3);
  }

  private measure(): void {
    const width: number = this.context.width;
    const height: number = this.context.height;
    if (width <= 0 || height <= 0) {
      return;
    }
    this.chartWidth = width;
    this.chartPixelHeight = height;
    this.ready = true;
    this.redraw();
    if (this.playToken > 0 && this.loadProgress === 0) {
      this.loadScheduled = true;
    }
    if (this.loadScheduled) {
      this.loadScheduled = false;
      this.animateLoad();
    }
  }

  private onPlayTokenChanged(): void {
    if (this.loadTimer >= 0) {
      return;
    }
    if (this.ready && this.chartWidth >= 20) {
      this.animateLoad();
    } else {
      this.loadScheduled = true;
    }
  }

  /** 折线与面积从左到右扫入。 */
  private animateLoad(): void {
    if (this.loadTimer >= 0) {
      return;
    }
    this.loadProgress = 0;
    this.loadTimer = 0;
    if (AppStorage.get<boolean>('instantCharts') === true) {
      this.loadProgress = 1;
      this.redraw();
      this.loadTimer = -1;
      return;
    }
    this.frameTick = 0;
    const animator: AnimatorResult = this.getUIContext().createAnimator({
      duration: 1800,
      easing: 'ease-out',
      delay: 0,
      fill: 'forwards',
      direction: 'normal',
      iterations: 1,
      begin: 0,
      end: 1
    });
    this.loadAnimator = animator;
    animator.onFrame = (progress: number) => {
      this.frameTick += 1;
      if (this.frameTick % 2 === 1) {
        return;
      }
      this.loadProgress = progress;
      this.redraw();
    };
    animator.onFinish = () => {
      this.loadProgress = 1;
      this.redraw();
      this.loadTimer = -1;
      this.loadAnimator = undefined;
    };
    animator.play();
  }

  private scheduleMeasure(): void {
    if (this.redrawTimer >= 0) {
      clearTimeout(this.redrawTimer);
    }
    this.redrawTimer = setTimeout(() => {
      this.redrawTimer = -1;
      this.measure();
    }, 16);
  }

  private redraw(): void {
    if (!this.ready || this.chartWidth < 20 || this.chartPixelHeight < 20) {
      return;
    }
    const count: number = Math.min(this.values.length, this.labels.length);
    if (count < 2) {
      return;
    }
    const ctx: CanvasRenderingContext2D = this.context;
    const density: number = this.getUIContext().vp2px(1);
    const width: number = this.chartWidth;
    const height: number = this.chartPixelHeight;
    ctx.clearRect(0, 0, width, height);

    const left: number = 30 * density;
    const right: number = 10 * density;
    const top: number = 12 * density;
    const bottom: number = 24 * density;
    const plotWidth: number = width - left - right;
    const plotHeight: number = height - top - bottom;

    let maximum: number = 0;
    for (const value of this.values) {
      maximum = Math.max(maximum, value);
    }
    const axisMax: number = this.axisMaximum(maximum);

    // 网格与纵轴刻度
    ctx.font = (9 * density).toString() + 'px sans-serif';
    ctx.textAlign = 'right';
    ctx.textBaseline = 'middle';
    for (let line = 0; line <= 3; line++) {
      const ratio: number = line / 3;
      const y: number = top + plotHeight * ratio;
      ctx.beginPath();
      ctx.strokeStyle = this.scheme().divider;
      ctx.lineWidth = 0.7 * density;
      ctx.moveTo(left, y);
      ctx.lineTo(width - right, y);
      ctx.stroke();
      ctx.fillStyle = this.scheme().textTertiary;
      ctx.fillText(Math.round(axisMax * (1 - ratio)).toString(), left - 7 * density, y);
    }

    const xs: number[] = [];
    const ys: number[] = [];
    for (let index = 0; index < count; index++) {
      const x: number = left + plotWidth * index / (count - 1);
      const y: number = top + plotHeight * (1 - this.values[index] / axisMax);
      xs.push(x);
      ys.push(y);
    }

    // 面积渐变
    ctx.save();
    ctx.beginPath();
    ctx.rect(left, top, plotWidth * this.loadProgress, plotHeight);
    ctx.clip();
    const gradient: CanvasGradient = ctx.createLinearGradient(0, top, 0, top + plotHeight);
    gradient.addColorStop(0, this.withAlpha(this.color, 0.22));
    gradient.addColorStop(1, this.withAlpha(this.color, 0.01));
    ctx.beginPath();
    ctx.moveTo(xs[0], top + plotHeight);
    for (let index = 0; index < count; index++) {
      ctx.lineTo(xs[index], ys[index]);
    }
    ctx.lineTo(xs[count - 1], top + plotHeight);
    ctx.closePath();
    ctx.fillStyle = gradient;
    ctx.fill();

    // 折线
    ctx.beginPath();
    for (let index = 0; index < count; index++) {
      if (index === 0) {
        ctx.moveTo(xs[index], ys[index]);
      } else {
        ctx.lineTo(xs[index], ys[index]);
      }
    }
    ctx.strokeStyle = this.color;
    ctx.lineWidth = 2.2 * density;
    ctx.lineJoin = 'round';
    ctx.lineCap = 'round';
    ctx.stroke();

    // 数据点
    for (let index = 0; index < count; index++) {
      ctx.beginPath();
      ctx.arc(xs[index], ys[index], 2.2 * density, 0, Math.PI * 2);
      ctx.fillStyle = this.scheme().surface;
      ctx.fill();
      ctx.strokeStyle = this.color;
      ctx.lineWidth = 1.3 * density;
      ctx.stroke();
    }
    ctx.restore();

    // 星期刻度
    ctx.font = (9 * density).toString() + 'px sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'top';
    ctx.fillStyle = this.scheme().textTertiary;
    for (let index = 0; index < count; index++) {
      ctx.fillText(this.labels[index], xs[index], height - 18 * density);
    }
  }

  build() {
    Canvas(this.context)
      .width('100%')
      .height(this.chartHeight)
      .onReady(() => this.measure())
      .onAreaChange((oldValue: Area, newValue: Area) => this.scheduleMeasure())
  }
}