import { AnimatorResult } from '@ohos.animator';
import { AlertTypeSlice } from '../viewmodel/AlertStats';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';

/**
 * 告警类型环形图。
 *
 * 环形分段留缺口并使用圆头端点，分类名称与百分比以单行形式排在环形外侧；
 * 标签位置会按画布边界做收敛，避免窄屏或底部溢出。
 */
@Component
export struct AlertTypeDonut {
  @StorageProp('themeMode') @Watch('redraw') themeMode: string = ThemeMode.Light;
  @Prop @Watch('onDataChanged') slices: AlertTypeSlice[] = [];
  @Prop @Watch('onDataChanged') total: number = 0;
  /** 卡片入场完成令牌，驱动环形扫描。 */
  @Prop @Watch('onPlayTokenChanged') playToken: number = 0;

  private donutHeight: number = 360;
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private chartWidth: number = 0;
  private chartHeight: number = 0;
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

  private sliceColor(index: number): string {
    if (index === 0) {
      return this.scheme().danger;
    }
    if (index === 1) {
      return this.scheme().statAmberAccent;
    }
    if (index === 2) {
      return this.scheme().accent;
    }
    if (index === 3) {
      return this.scheme().textTertiary;
    }
    return this.scheme().success;
  }

  private onDataChanged(): void {
    this.redraw();
  }

  private measure(): void {
    const width: number = this.context.width;
    const height: number = this.context.height;
    if (width <= 0 || height <= 0) {
      return;
    }
    this.chartWidth = width;
    this.chartHeight = height;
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

  /** 环形图从顶部顺时针扫描展开。 */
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
      duration: 2000,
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
    if (!this.ready || this.chartWidth < 20 || this.chartHeight < 20) {
      return;
    }
    const ctx: CanvasRenderingContext2D = this.context;
    const density: number = this.getUIContext().vp2px(1);
    const width: number = this.chartWidth;
    const height: number = this.chartHeight;
    ctx.clearRect(0, 0, width, height);

    const centerX: number = width / 2;
    const centerY: number = height / 2;
    const radius: number = Math.max(38 * density,
      Math.min(72 * density, width * 0.15, height / 2 - 50 * density));
    // 圆环宽度与可见缺口都随半径收敛，保证不同尺寸下分段间距一致
    const ringWidth: number = Math.min(18 * density, radius * 0.25);
    const visualGap: number = Math.min(7 * density, radius * 0.10);

    let sum: number = 0;
    let nonZero: number = 0;
    for (const slice of this.slices) {
      sum += slice.count;
      if (slice.count > 0) {
        nonZero += 1;
      }
    }

    if (sum <= 0) {
      ctx.beginPath();
      ctx.strokeStyle = this.scheme().surfaceMuted;
      ctx.lineWidth = ringWidth;
      ctx.arc(centerX, centerY, radius, 0, Math.PI * 2);
      ctx.stroke();
      return;
    }

    const gap: number = nonZero > 1 ? (visualGap + ringWidth) / radius : 0;
    const visibleEnd: number = -Math.PI / 2 + Math.PI * 2 * this.loadProgress;
    let angle: number = -Math.PI / 2;
    for (let index = 0; index < this.slices.length; index++) {
      const slice: AlertTypeSlice = this.slices[index];
      if (slice.count <= 0) {
        continue;
      }
      const sweep: number = Math.PI * 2 * slice.count / sum;
      const arcStart: number = angle + gap / 2;
      const arcEnd: number = Math.min(angle + sweep - gap / 2, visibleEnd);
      if (arcEnd > arcStart) {
        ctx.beginPath();
        ctx.strokeStyle = this.sliceColor(index);
        ctx.lineWidth = ringWidth;
        ctx.lineCap = 'round';
        ctx.arc(centerX, centerY, radius, arcStart, arcEnd);
        ctx.stroke();
      } else if (angle + sweep / 2 <= visibleEnd) {
        // 极小占比不足一个缺口时画圆点，仍保留该分类
        const mid: number = angle + sweep / 2;
        ctx.beginPath();
        ctx.fillStyle = this.sliceColor(index);
        ctx.arc(centerX + Math.cos(mid) * radius, centerY + Math.sin(mid) * radius,
          ringWidth / 2, 0, Math.PI * 2);
        ctx.fill();
      }

      // 扫入完成后绘制单行标签，避免加载中被裁切
      if (this.loadProgress < 0.995) {
        angle += sweep;
        continue;
      }
      // 单行标签：分类名称与百分比并排，位置按画布边界收敛
      const mid: number = angle + sweep / 2;
      const cos: number = Math.cos(mid);
      const sin: number = Math.sin(mid);
      const side: boolean = Math.abs(cos) >= 0.35;
      const labelRadius: number = radius + ringWidth / 2 + 13 * density;
      const labelX: number = centerX + cos * labelRadius;
      const labelY: number = centerY + sin * labelRadius;
      const labelText: string = slice.label + ' ' +
        Math.round(slice.count * 100 / sum).toString() + '%';

      ctx.font = (10.5 * density).toString() + 'px sans-serif';
      const textWidth: number = ctx.measureText(labelText).width;
      let textX: number = labelX;
      let textY: number = labelY;
      const leftAlign: boolean = cos >= 0;
      if (side) {
        textX = labelX + (leftAlign ? 6 * density : -6 * density);
        if (leftAlign) {
          textX = Math.min(textX, width - 8 * density - textWidth);
        } else {
          textX = Math.max(textX, 8 * density + textWidth);
        }
      } else {
        textY = labelY + (sin < 0 ? -11 * density : 11 * density);
        if (textX - textWidth / 2 < 8 * density) {
          textX = 8 * density + textWidth / 2;
        }
        if (textX + textWidth / 2 > width - 8 * density) {
          textX = width - 8 * density - textWidth / 2;
        }
      }
      textY = Math.max(14 * density, Math.min(height - 14 * density, textY));

      const startX: number = centerX + cos * (radius + ringWidth / 2 + 3 * density);
      const startY: number = centerY + sin * (radius + ringWidth / 2 + 3 * density);
      ctx.beginPath();
      ctx.strokeStyle = this.scheme().borderStrong;
      ctx.lineWidth = 0.8 * density;
      ctx.moveTo(startX, startY);
      if (side) {
        ctx.lineTo(labelX, labelY);
        ctx.lineTo(textX, labelY);
      } else {
        ctx.lineTo(labelX, labelY);
      }
      ctx.stroke();

      ctx.textAlign = side ? (leftAlign ? 'left' : 'right') : 'center';
      ctx.textBaseline = 'middle';
      ctx.fillStyle = this.scheme().textPrimary;
      ctx.fillText(labelText, textX, textY);

      angle += sweep;
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Canvas(this.context)
        .width('100%')
        .height(this.donutHeight)
        .onReady(() => {
          this.measure();
          setTimeout(() => this.measure(), 120);
        })
        .onAreaChange((oldValue: Area, newValue: Area) => this.scheduleMeasure())

      Column({ space: 1 }) {
        Text(this.total.toString())
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
        Text('告警总数')
          .fontSize(9)
          .fontColor(this.scheme().textTertiary)
      }
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height(this.donutHeight)
  }
}