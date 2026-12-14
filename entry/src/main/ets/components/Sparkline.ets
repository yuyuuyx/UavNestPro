import { AnimatorResult } from '@ohos.animator';

/** 迷你趋势的采样点数量。 */
const SPARK_POINTS: number = 32;

/**
 * 同色渐变迷你趋势线。
 *
 * 首页环境监测卡与地图机巢卡共用同一套绘制逻辑：曲线下方铺渐变面积，
 * 上方描一条圆头曲线。曲线为装饰性示意，用 phase 区分不同指标。
 */
@Component
export struct Sparkline {
  @Prop @Watch('redraw') color: string = '#2563EB';
  /** 曲线相位，用于区分不同指标的波形。 */
  @Prop @Watch('redraw') phase: number = 0;
  /** 机巢种子：同一机巢稳定、不同机巢波形不同。 */
  @Prop @Watch('redraw') seed: number = 0;
  /** 曲线基线位置 0—1，由指标读数换算，让曲线高低与该机巢数据对应。 */
  @Prop @Watch('redraw') level: number = 0.55;
  /** 画布高度（vp）。 */
  @Prop sparkHeight: number = 26;
  /** 首页环境卡在卡片入场完成后递增，驱动折线扫入。 */
  @Prop @Watch('onChartTokenChanged') chartToken: number = 0;
  /** 无外部令牌时（如地图卡片）自动加载。 */
  @Prop autoLoad: boolean = false;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private canvasWidth: number = 0;
  private canvasHeight: number = 0;
  private redrawTimer: number = -1;
  private loadTimer: number = -1;
  private loadProgress: number = 0;
  private loadScheduled: boolean = false;
  private loadStarted: boolean = false;
  private loadAnimator: AnimatorResult | undefined = undefined;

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

  /**
   * 把 #RRGGBB 颜色转成带透明度的 rgba，供渐变填充使用。
   *
   * @param color 十六进制颜色
   * @param alpha 透明度 0—1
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

  private measure(): void {
    const width: number = this.context.width;
    const height: number = this.context.height;
    if (width <= 0 || height <= 0) {
      return;
    }
    this.canvasWidth = width;
    this.canvasHeight = height;
    this.redraw();
    if (this.chartToken > 0 && !this.loadStarted) {
      this.loadScheduled = true;
    }
    if (this.loadScheduled) {
      this.loadScheduled = false;
      this.animateLoad();
    } else if (this.autoLoad && !this.loadStarted) {
      setTimeout(() => this.animateLoad(), 220);
    }
  }

  private onChartTokenChanged(): void {
    if (this.loadTimer >= 0) {
      return;
    }
    if (this.canvasWidth >= 6 && this.canvasHeight >= 6) {
      this.animateLoad();
    } else {
      this.loadScheduled = true;
    }
  }

  /** 迷你折线从左到右扫入。 */
  private animateLoad(): void {
    if (this.loadTimer >= 0) {
      return;
    }
    if (this.canvasWidth < 6 || this.canvasHeight < 6) {
      this.loadScheduled = true;
      return;
    }
    this.loadStarted = true;
    if (AppStorage.get<boolean>('instantCharts') === true) {
      this.loadProgress = 1;
      this.redraw();
      return;
    }
    this.loadProgress = 0;
    this.loadTimer = 0;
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

  /**
   * 绘制迷你趋势：先填充渐变面积，再描一条圆头曲线。
   */
  private redraw(): void {
    if (this.canvasWidth < 6 || this.canvasHeight < 6) {
      return;
    }
    const ctx: CanvasRenderingContext2D = this.context;
    const density: number = this.getUIContext().vp2px(1);
    const width: number = this.canvasWidth;
    const height: number = this.canvasHeight;
    ctx.clearRect(0, 0, width, height);
    ctx.save();
    ctx.beginPath();
    ctx.rect(0, 0, width * this.loadProgress, height);
    ctx.clip();

    const xs: number[] = [];
    const ys: number[] = [];
    const shift: number = this.phase + this.seed;
    const offset: number = this.level - 0.55;
    for (let i = 0; i < SPARK_POINTS; i++) {
      const t: number = i / (SPARK_POINTS - 1);
      const wave: number = 0.55 + offset + Math.sin(t * Math.PI * 2 + shift) * 0.30 +
        Math.sin(t * Math.PI * 4.6 + shift * 1.7) * 0.09;
      const ratio: number = Math.max(0.08, Math.min(0.94, wave));
      xs.push(t * width);
      ys.push(height - ratio * height);
    }

    const gradient: CanvasGradient = ctx.createLinearGradient(0, 0, 0, height);
    gradient.addColorStop(0, this.withAlpha(this.color, 0.30));
    gradient.addColorStop(1, this.withAlpha(this.color, 0.02));
    ctx.beginPath();
    ctx.moveTo(0, height);
    for (let i = 0; i < SPARK_POINTS; i++) {
      ctx.lineTo(xs[i], ys[i]);
    }
    ctx.lineTo(width, height);
    ctx.closePath();
    ctx.fillStyle = gradient;
    ctx.fill();

    ctx.beginPath();
    for (let i = 0; i < SPARK_POINTS; i++) {
      if (i === 0) {
        ctx.moveTo(xs[i], ys[i]);
      } else {
        ctx.lineTo(xs[i], ys[i]);
      }
    }
    ctx.strokeStyle = this.color;
    ctx.lineWidth = Math.max(1.1, 1.7 * density);
    ctx.lineJoin = 'round';
    ctx.lineCap = 'round';
    ctx.stroke();
    ctx.restore();
  }

  build() {
    Canvas(this.context)
      .width('100%')
      .height(this.sparkHeight)
      .onReady(() => this.measure())
      .onAreaChange((oldValue: Area, newValue: Area) => this.scheduleMeasure())
  }
}