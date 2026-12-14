import { AnimatorResult } from '@ohos.animator';
import { formatHourMinute } from '../common/Formatters';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';

/**
 * 单指标 24 小时折线图。
 *
 * 设计要点：浅灰网格、渐变填充、圆角折线、默认隐藏数据点；
 * 选中时显示竖线、时间、具体数值，超过阈值时用警示色标记异常段。
 */
@Component
export struct TrendChart {
  @StorageProp('themeMode') @Watch('redraw') themeMode: string = ThemeMode.Light;
  @Prop @Watch('onDataChanged') values: number[] = [];
  @Prop @Watch('onDataChanged') times: number[] = [];
  @Prop @Watch('redraw') color: string = '#2F7BFF';
  @Prop @Watch('redraw') unit: string = '';
  @Prop @Watch('redraw') fillStart: string = 'rgba(37, 99, 235, 0.20)';
  @Prop @Watch('redraw') fillEnd: string = 'rgba(37, 99, 235, 0.01)';
  /** 阈值；<= 0 表示不显示阈值线。 */
  @Prop @Watch('redraw') threshold: number = 0;
  @Prop chartHeight: number = 210;
  /** 等待所在卡片入场完成后再开始绘制。 */
  @Prop startDelay: number = 350;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private chartWidth: number = 0;
  private chartPixelHeight: number = 0;
  private ready: boolean = false;
  private selectedIndex: number = -1;
  private plotLeft: number = 0;
  private plotWidth: number = 0;
  private plotTop: number = 0;
  private loadTimer: number = -1;
  private loadProgress: number = 0;
  private loadScheduled: boolean = false;
  private loadAnimator: AnimatorResult | undefined = undefined;
  private frameTick: number = 0;

  aboutToDisappear(): void {
    if (this.loadAnimator !== undefined) {
      this.loadAnimator.cancel();
      this.loadAnimator = undefined;
    }
    this.loadTimer = -1;
  }

  /** 折线从左到右扫入。 */
  private animateLoad(): void {
    if (this.loadTimer >= 0) {
      clearInterval(this.loadTimer);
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

  private replayLoad(): void {
    if (this.loadTimer >= 0) {
      return;
    }
    this.animateLoad();
  }

  private scheduleLoad(): void {
    if (this.loadScheduled || this.loadTimer >= 0) {
      return;
    }
    this.loadScheduled = true;
    setTimeout(() => {
      this.loadScheduled = false;
      this.animateLoad();
    }, this.startDelay);
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private onDataChanged(): void {
    this.selectedIndex = this.values.length > 0 ? this.values.length - 1 : -1;
    this.redraw();
  }

  /**
   * 取一个易读的刻度步长。
   *
   * @param raw 原始步长
   * @returns 1 / 2 / 5 × 10^n 形式的步长
   */
  private niceStep(raw: number): number {
    if (raw <= 0) {
      return 1;
    }
    const magnitude: number = Math.pow(10, Math.floor(Math.log10(raw)));
    const normalized: number = raw / magnitude;
    let factor: number = 1;
    if (normalized > 5) {
      factor = 10;
    } else if (normalized > 2) {
      factor = 5;
    } else if (normalized > 1) {
      factor = 2;
    }
    return factor * magnitude;
  }

  private valueText(value: number): string {
    const text: string = this.unit === '℃' ? value.toFixed(1) : Math.round(value).toString();
    return text + this.unit;
  }

  /**
   * 触摸位置对应的数据点下标。
   *
   * @param xPx 画布内的像素坐标
   * @returns 数据点下标
   */
  private indexAt(xPx: number): number {
    if (this.plotWidth <= 0 || this.values.length === 0) {
      return -1;
    }
    const ratio: number = (xPx - this.plotLeft) / this.plotWidth;
    const index: number = Math.round(ratio * (this.values.length - 1));
    return Math.min(this.values.length - 1, Math.max(0, index));
  }

  private redraw(): void {
    if (!this.ready || this.chartWidth < 10 || this.chartPixelHeight < 10 || this.values.length < 2) {
      return;
    }
    const ctx: CanvasRenderingContext2D = this.context;
    const density: number = this.getUIContext().vp2px(1);
    const width: number = this.chartWidth;
    const height: number = this.chartPixelHeight;
    ctx.clearRect(0, 0, width, height);

    const count: number = Math.min(this.values.length, this.times.length);
    if (count < 2) {
      return;
    }

    const right: number = 10 * density;
    const top: number = 22 * density;
    const bottom: number = 24 * density;

    let minValue: number = this.values[0];
    let maxValue: number = this.values[0];
    for (const value of this.values) {
      minValue = Math.min(minValue, value);
      maxValue = Math.max(maxValue, value);
    }
    const dataRange: number = Math.max(0.001, maxValue - minValue);
    // 阈值接近当前范围时才画阈值线，避免把曲线压得过扁
    const hasThreshold: boolean = this.threshold > 0 && this.threshold <= maxValue + dataRange * 0.25;
    if (hasThreshold) {
      maxValue = Math.max(maxValue, this.threshold);
    }

    const step: number = this.niceStep((maxValue - minValue) / 4);
    minValue = Math.floor(minValue / step) * step;
    maxValue = Math.ceil(maxValue / step) * step;
    if (maxValue - minValue < step * 2) {
      maxValue = minValue + step * 2;
    }
    const tickCount: number = Math.round((maxValue - minValue) / step);

    // 纵轴宽度按最宽刻度文字自适应，避免左侧留出大片空白
    ctx.font = (9.5 * density).toString() + 'px sans-serif';
    let maxLabelWidth: number = 0;
    for (let i = 0; i <= tickCount; i++) {
      const labelValue: number = Math.round(maxValue - step * i);
      maxLabelWidth = Math.max(maxLabelWidth, ctx.measureText(labelValue.toString() + this.unit).width);
    }
    const left: number = maxLabelWidth + 8 * density;
    const plotWidth: number = width - left - right;
    const plotHeight: number = height - top - bottom;
    if (plotWidth <= 0 || plotHeight <= 0) {
      return;
    }
    this.plotLeft = left;
    this.plotWidth = plotWidth;
    this.plotTop = top;

    const xs: number[] = [];
    const ys: number[] = [];
    for (let i = 0; i < count; i++) {
      xs.push(left + plotWidth * i / (count - 1));
      const ratio: number = (this.values[i] - minValue) / (maxValue - minValue);
      ys.push(top + plotHeight * (1 - ratio));
    }

    // 横向网格与纵轴刻度
    ctx.textAlign = 'right';
    for (let i = 0; i <= tickCount; i++) {
      const y: number = top + plotHeight * i / tickCount;
      ctx.beginPath();
      ctx.strokeStyle = 'rgba(132, 150, 173, 0.14)';
      ctx.lineWidth = 1;
      ctx.moveTo(left, y);
      ctx.lineTo(width - right, y);
      ctx.stroke();

      const labelValue: number = Math.round(maxValue - step * i);
      ctx.fillStyle = 'rgba(132, 150, 173, 0.95)';
      ctx.font = (9.5 * density).toString() + 'px sans-serif';
      ctx.fillText(labelValue.toString() + this.unit, left - 5 * density, y + 3.5 * density);
    }

    // 纵向网格与横轴时间
    const labelIndexes: number[] = [0, Math.floor((count - 1) / 4), Math.floor((count - 1) / 2),
      Math.floor((count - 1) * 3 / 4), count - 1];
    for (let i = 0; i < labelIndexes.length; i++) {
      const x: number = xs[labelIndexes[i]];
      ctx.beginPath();
      ctx.strokeStyle = 'rgba(132, 150, 173, 0.08)';
      ctx.lineWidth = 1;
      ctx.moveTo(x, top);
      ctx.lineTo(x, top + plotHeight);
      ctx.stroke();
    }

    // 阈值线
    if (hasThreshold) {
      const thresholdY: number = top + plotHeight * (1 - (this.threshold - minValue) / (maxValue - minValue));
      ctx.beginPath();
      ctx.strokeStyle = 'rgba(217, 119, 6, 0.72)';
      ctx.lineWidth = 1;
      ctx.setLineDash([4 * density, 4 * density]);
      ctx.moveTo(left, thresholdY);
      ctx.lineTo(width - right, thresholdY);
      ctx.stroke();
      ctx.setLineDash([]);
      ctx.textAlign = 'right';
      ctx.fillStyle = 'rgba(217, 119, 6, 0.95)';
      ctx.font = (9 * density).toString() + 'px sans-serif';
      ctx.fillText('阈值 ' + this.valueText(this.threshold), width - right, thresholdY - 4 * density);
    }

    // 曲线下方渐变填充
    ctx.save();
    ctx.beginPath();
    ctx.rect(left, top, plotWidth * this.loadProgress, plotHeight);
    ctx.clip();
    const gradient = ctx.createLinearGradient(0, top, 0, top + plotHeight);
    gradient.addColorStop(0, this.fillStart);
    gradient.addColorStop(1, this.fillEnd);
    ctx.beginPath();
    ctx.moveTo(xs[0], top + plotHeight);
    for (let i = 0; i < count; i++) {
      ctx.lineTo(xs[i], ys[i]);
    }
    ctx.lineTo(xs[count - 1], top + plotHeight);
    ctx.closePath();
    ctx.fillStyle = gradient;
    ctx.fill();

    // 主折线
    ctx.beginPath();
    for (let i = 0; i < count; i++) {
      if (i === 0) {
        ctx.moveTo(xs[i], ys[i]);
      } else {
        ctx.lineTo(xs[i], ys[i]);
      }
    }
    ctx.strokeStyle = this.color;
    ctx.lineWidth = 2.2 * density;
    ctx.lineJoin = 'round';
    ctx.lineCap = 'round';
    ctx.stroke();

    // 超阈值段用警示色覆盖
    if (hasThreshold) {
      ctx.strokeStyle = this.scheme().danger;
      ctx.lineWidth = 2.2 * density;
      for (let i = 1; i < count; i++) {
        if (this.values[i] >= this.threshold || this.values[i - 1] >= this.threshold) {
          ctx.beginPath();
          ctx.moveTo(xs[i - 1], ys[i - 1]);
          ctx.lineTo(xs[i], ys[i]);
          ctx.stroke();
        }
      }
    }
    ctx.restore();

    // 横轴时间：4-6 个关键刻度
    ctx.textAlign = 'center';
    ctx.fillStyle = 'rgba(132, 150, 173, 0.95)';
    ctx.font = (9.5 * density).toString() + 'px sans-serif';
    for (const index of labelIndexes) {
      ctx.fillText(formatHourMinute(this.times[index]), xs[index], height - 6 * density);
    }

    // 选中点：默认选中最新一个点
    if (this.selectedIndex < 0 || this.selectedIndex >= count) {
      this.selectedIndex = count - 1;
    }
    const selectedX: number = xs[this.selectedIndex];
    const selectedY: number = ys[this.selectedIndex];

    ctx.beginPath();
    ctx.strokeStyle = 'rgba(23, 56, 95, 0.30)';
    ctx.lineWidth = 1;
    ctx.moveTo(selectedX, top);
    ctx.lineTo(selectedX, top + plotHeight);
    ctx.stroke();

    // 顶部时间
    ctx.fillStyle = this.scheme().textPrimary;
    ctx.font = 'bold ' + (11 * density).toString() + 'px sans-serif';
    if (selectedX < left + 34 * density) {
      ctx.textAlign = 'left';
      ctx.fillText(formatHourMinute(this.times[this.selectedIndex]), left, 13 * density);
    } else if (selectedX > width - right - 34 * density) {
      ctx.textAlign = 'right';
      ctx.fillText(formatHourMinute(this.times[this.selectedIndex]), width - right, 13 * density);
    } else {
      ctx.textAlign = 'center';
      ctx.fillText(formatHourMinute(this.times[this.selectedIndex]), selectedX, 13 * density);
    }

    // 选中点数值提示
    const tipText: string = this.valueText(this.values[this.selectedIndex]);
    ctx.font = 'bold ' + (10 * density).toString() + 'px sans-serif';
    const textWidth: number = ctx.measureText(tipText).width;
    const boxWidth: number = textWidth + 12 * density;
    const boxHeight: number = 16 * density;
    let boxX: number = selectedX - boxWidth / 2;
    boxX = Math.min(width - right - boxWidth, Math.max(left, boxX));
    let boxY: number = selectedY - boxHeight - 6 * density;
    if (boxY < top) {
      boxY = selectedY + 8 * density;
    }
    ctx.fillStyle = this.scheme().surface;
    ctx.fillRect(boxX, boxY, boxWidth, boxHeight);
    ctx.strokeStyle = 'rgba(132, 150, 173, 0.35)';
    ctx.lineWidth = 1;
    ctx.strokeRect(boxX, boxY, boxWidth, boxHeight);
    ctx.fillStyle = this.color;
    ctx.textAlign = 'center';
    ctx.fillText(tipText, boxX + boxWidth / 2, boxY + 11.5 * density);

    ctx.beginPath();
    ctx.arc(selectedX, selectedY, 3.2 * density, 0, Math.PI * 2);
    ctx.fillStyle = this.color;
    ctx.fill();
    ctx.strokeStyle = this.scheme().surface;
    ctx.lineWidth = 1.5 * density;
    ctx.stroke();
  }

  build() {
    Canvas(this.context)
      .width('100%')
      .height(this.chartHeight)
      .onReady(() => {
        this.chartWidth = this.context.width;
        this.chartPixelHeight = this.context.height;
        this.ready = true;
        if (this.selectedIndex < 0) {
          this.selectedIndex = this.values.length > 0 ? this.values.length - 1 : -1;
        }
        this.redraw();
        this.scheduleLoad();
      })
      .onAreaChange((oldValue: Area, newValue: Area) => {
        const width: number = Number(newValue.width);
        const height: number = Number(newValue.height);
        if (width > 0 && height > 0 &&
          (Math.abs(width - this.chartWidth) > 0.5 || Math.abs(height - this.chartPixelHeight) > 0.5)) {
          this.chartWidth = width;
          this.chartPixelHeight = height;
          this.ready = true;
          this.redraw();
        }
      })
      .onTouch((event: TouchEvent) => {
        if (event.touches.length === 0) {
          return;
        }
        if (event.type === TouchType.Down || event.type === TouchType.Move) {
          const xPx: number = event.touches[0].x;
          const index: number = this.indexAt(xPx);
          if (index >= 0 && index !== this.selectedIndex) {
            this.selectedIndex = index;
            this.redraw();
          }
        }
      })
      .onVisibleAreaChange([0.05], (isVisible: boolean, currentRatio: number) => {
        if (isVisible) {
          this.scheduleLoad();
        }
      })
  }
}