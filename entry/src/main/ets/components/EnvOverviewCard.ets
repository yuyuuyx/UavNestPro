import { Nest } from '../model/Nest';
import { Dimens } from '../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../theme/AppTheme';

/** 首页环境监测概览：真实温度分布 + 平均温湿度/光照。 */
@Component
export struct EnvOverviewCard {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop @Watch('redraw') nests: Nest[] = [];
  @Prop @Watch('redraw') averageTemperature: string = '--';
  @Prop @Watch('redraw') averageHumidity: string = '--';
  @Prop @Watch('redraw') averageIlluminance: string = '--';
  onDetail: () => void = () => {
  };

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private chartWidth: number = 0;
  private chartHeight: number = 0;
  private ready: boolean = false;

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private temperaturePoints(): number[] {
    const values: number[] = [];
    for (const nest of this.nests) {
      if (nest.temperature !== null) {
        values.push(nest.temperature);
      }
    }
    return values;
  }

  private temperatureLabels(): string[] {
    const labels: string[] = [];
    for (const nest of this.nests) {
      if (nest.temperature !== null) {
        labels.push(nest.deviceId.slice(-2));
      }
    }
    return labels;
  }

  private redraw(): void {
    if (!this.ready || this.chartWidth < 10 || this.chartHeight < 10) {
      return;
    }
    const ctx: CanvasRenderingContext2D = this.context;
    const width: number = this.chartWidth;
    const height: number = this.chartHeight;
    ctx.clearRect(0, 0, width, height);

    const points: number[] = this.temperaturePoints();
    const labels: string[] = this.temperatureLabels();
    const left: number = 26;
    const right: number = 10;
    const top: number = 12;
    const bottom: number = 24;
    const plotWidth: number = width - left - right;
    const plotHeight: number = height - top - bottom;
    if (plotWidth <= 0 || plotHeight <= 0) {
      return;
    }

    let minValue: number = 0;
    let maxValue: number = 40;
    if (points.length > 0) {
      minValue = points[0];
      maxValue = points[0];
      for (const value of points) {
        minValue = Math.min(minValue, value);
        maxValue = Math.max(maxValue, value);
      }
      minValue = Math.floor(minValue / 10) * 10 - 5;
      maxValue = Math.ceil(maxValue / 10) * 10 + 5;
      if (maxValue - minValue < 20) {
        maxValue = minValue + 20;
      }
    }

    ctx.strokeStyle = 'rgba(37, 99, 235, 0.10)';
    ctx.lineWidth = 0.6;
    ctx.font = '9px sans-serif';
    ctx.fillStyle = 'rgba(132, 150, 173, 0.9)';
    for (let i = 0; i <= 3; i++) {
      const y: number = top + plotHeight * i / 3;
      ctx.beginPath();
      ctx.moveTo(left, y);
      ctx.lineTo(width - right, y);
      ctx.stroke();
      const labelValue: number = Math.round(maxValue - (maxValue - minValue) * i / 3);
      ctx.fillText(labelValue.toString() + '°', 2, y + 3);
    }

    if (points.length === 0) {
      ctx.fillStyle = 'rgba(132, 150, 173, 1)';
      ctx.font = '11px sans-serif';
      ctx.fillText('暂无温度数据', left + 8, top + plotHeight / 2);
      return;
    }

    const step: number = points.length === 1 ? 0 : plotWidth / (points.length - 1);
    const xs: number[] = [];
    const ys: number[] = [];
    for (let i = 0; i < points.length; i++) {
      xs.push(left + step * i);
      const ratio: number = (points[i] - minValue) / (maxValue - minValue);
      ys.push(top + plotHeight * (1 - ratio));
    }

    const gradient = ctx.createLinearGradient(0, top, 0, top + plotHeight);
    gradient.addColorStop(0, 'rgba(37, 99, 235, 0.24)');
    gradient.addColorStop(1, 'rgba(37, 99, 235, 0.01)');

    ctx.beginPath();
    ctx.moveTo(xs[0], top + plotHeight);
    for (let i = 0; i < points.length; i++) {
      ctx.lineTo(xs[i], ys[i]);
    }
    ctx.lineTo(xs[xs.length - 1], top + plotHeight);
    ctx.closePath();
    ctx.fillStyle = gradient;
    ctx.fill();

    ctx.beginPath();
    for (let i = 0; i < points.length; i++) {
      if (i === 0) {
        ctx.moveTo(xs[i], ys[i]);
      } else {
        ctx.lineTo(xs[i], ys[i]);
      }
    }
    ctx.strokeStyle = '#2F7BFF';
    ctx.lineWidth = 2;
    ctx.lineJoin = 'round';
    ctx.lineCap = 'round';
    ctx.stroke();

    for (let i = 0; i < points.length; i++) {
      ctx.beginPath();
      ctx.arc(xs[i], ys[i], 3, 0, Math.PI * 2);
      ctx.fillStyle = '#FFFFFF';
      ctx.fill();
      ctx.strokeStyle = '#2F7BFF';
      ctx.lineWidth = 1.6;
      ctx.stroke();
    }

    ctx.fillStyle = 'rgba(132, 150, 173, 0.95)';
    ctx.font = '9px sans-serif';
    for (let i = 0; i < points.length; i++) {
      ctx.fillText(labels[i], xs[i] - 5, height - 6);
    }
  }

  @Builder
  private metric(symbol: Resource, color: string, value: string, unit: string, label: string) {
    Row({ space: 8 }) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph(symbol)
          .fontSize(15)
          .fontColor([color])
      }
      .width(28)
      .height(28)
      .borderRadius(9)
      .backgroundColor('rgba(255, 255, 255, 0.66)')

      Column({ space: 1 }) {
        Row({ space: 2 }) {
          Text(value)
            .fontSize(Dimens.FONT_TITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
          if (unit.length > 0) {
            Text(unit)
              .fontSize(9)
              .fontColor(this.scheme().textTertiary)
          }
        }
        Text(label)
          .fontSize(9)
          .fontColor(this.scheme().textTertiary)
      }
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
  }

  build() {
    Column({ space: 10 }) {
      Row() {
        Row({ space: 6 }) {
          SymbolGlyph($r('sys.symbol.thermometer'))
            .fontSize(16)
            .fontColor([this.scheme().accent])
          Text('环境监测概览')
            .fontSize(Dimens.FONT_TITLE)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.scheme().textPrimary)
        }
        Blank()
        Row({ space: 2 }) {
          Text('查看详情')
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
          SymbolGlyph($r('sys.symbol.chevron_right'))
            .fontSize(11)
            .fontColor([this.scheme().textTertiary])
        }
        .onClick(() => this.onDetail())
      }
      .width('100%')

      Row({ space: 12 }) {
        Canvas(this.context)
          .width('100%')
          .layoutWeight(1)
          .height(142)
          .onReady(() => {
            this.chartWidth = this.context.width;
            this.chartHeight = this.context.height;
            this.ready = true;
            this.redraw();
          })
          .onAreaChange((oldValue: Area, newValue: Area) => {
            const width: number = Number(newValue.width);
            const height: number = Number(newValue.height);
            if (width > 0 && height > 0) {
              this.chartWidth = width;
              this.chartHeight = height;
              this.ready = true;
              this.redraw();
            }
          })

        Column({ space: 10 }) {
          this.metric($r('sys.symbol.thermometer'), '#F97316', this.averageTemperature, '℃', '平均温度')
          this.metric($r('sys.symbol.drop'), '#2563EB', this.averageHumidity, '%', '平均湿度')
          this.metric($r('sys.symbol.lightbulb'), '#F59E0B', this.averageIlluminance, 'lx', '平均光照')
        }
        .width(102)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding(Dimens.CARD_PADDING)
    .borderRadius(Dimens.HOME_CARD_RADIUS)
    .backgroundColor(this.scheme().homeGlass)
    .border({ width: 1, color: this.scheme().homeGlassBorder })
    .shadow({ radius: 16, color: this.scheme().shadow, offsetX: 0, offsetY: 6 })
  }
}