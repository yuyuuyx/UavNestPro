import { BitmapDescriptor, BitmapDescriptorFactory } from '@amap/amap_lbs_map3d';
import { image } from '@kit.ImageKit';
import { Logger } from '../../common/Logger';
import { NestStatus } from '../../model/Nest';
import { ColorScheme } from '../../theme/AppTheme';
import { statusStyleOf } from '../../theme/StatusStyles';

/**
 * 高德地图点标记图标工厂。
 *
 * 高德 Marker 只能使用位图图标，这里按机巢状态色在内存中绘制「圆环 + 白色描边」的圆点，
 * 使地图标记与首页、告警页的状态色保持一致；同一个状态只生成一次并缓存复用。
 */
export class AmapMarkerIcons {
  private static readonly CACHE: Map<string, BitmapDescriptor> = new Map<string, BitmapDescriptor>();

  /**
   * 取某个状态对应的标记图标。
   *
   * @param status 机巢状态
   * @param scheme 当前色板
   * @param sizePx 图标边长（px）
   * @returns 标记图标；绘制失败时返回 undefined，由调用方回退到默认图标
   */
  static of(status: NestStatus, scheme: ColorScheme, sizePx: number): BitmapDescriptor | undefined {
    const color: string = statusStyleOf(status, scheme).foreground;
    const key: string = status.toString() + '_' + color + '_' + sizePx.toString();
    const cached: BitmapDescriptor | undefined = AmapMarkerIcons.CACHE.get(key);
    if (cached !== undefined) {
      return cached;
    }
    const drawn: BitmapDescriptor | undefined = AmapMarkerIcons.draw(color, sizePx);
    const icon: BitmapDescriptor | undefined =
      drawn === undefined ? AmapMarkerIcons.fallback(status) : drawn;
    if (icon === undefined) {
      return undefined;
    }
    AmapMarkerIcons.CACHE.set(key, icon);
    return icon;
  }

  /**
   * 位图绘制失败时退回高德默认图标。
   *
   * @param status 机巢状态
   * @returns 默认图标；SDK 尚未就绪时返回 undefined
   */
  private static fallback(status: NestStatus): BitmapDescriptor | undefined {
    try {
      return BitmapDescriptorFactory.defaultMarker(AmapMarkerIcons.hueOf(status));
    } catch (error) {
      Logger.error('Failed to create the default AMap marker icon', error);
      return undefined;
    }
  }

  /**
   * 内存绘制圆形标记图标。
   *
   * 像素排布从外到内依次为：白色描边、状态色圆环、白色圆心，
   * 边缘按距离做一档抗锯齿，保证小尺寸图标也不出现硬锯齿。
   *
   * @param color 状态色（#RRGGBB）
   * @param sizePx 图标边长（px）
   * @returns 标记图标；颜色非法或绘制异常时返回 undefined
   */
  private static draw(color: string, sizePx: number): BitmapDescriptor | undefined {
    const rgb: number[] | undefined = AmapMarkerIcons.parseColor(color);
    if (rgb === undefined) {
      return undefined;
    }
    try {
      const size: number = Math.max(8, Math.round(sizePx));
      const buffer: ArrayBuffer = new ArrayBuffer(size * size * 4);
      const pixels: Uint8Array = new Uint8Array(buffer);
      const center: number = (size - 1) / 2;
      const outerRadius: number = size / 2 - 1;
      const ringWidth: number = Math.max(1.5, size * 0.09);
      const coreRadius: number = Math.max(1, size * 0.16);
      for (let y: number = 0; y < size; y++) {
        for (let x: number = 0; x < size; x++) {
          const dx: number = x - center;
          const dy: number = y - center;
          const distance: number = Math.sqrt(dx * dx + dy * dy);
          const alpha: number = AmapMarkerIcons.coverage(distance, outerRadius);
          if (alpha <= 0) {
            continue;
          }
          const offset: number = (y * size + x) * 4;
          const filled: boolean = distance > coreRadius && distance <= outerRadius - ringWidth;
          pixels[offset] = filled ? rgb[0] : 255;
          pixels[offset + 1] = filled ? rgb[1] : 255;
          pixels[offset + 2] = filled ? rgb[2] : 255;
          pixels[offset + 3] = Math.round(alpha * 255);
        }
      }
      const imageSize: image.Size = { width: size, height: size };
      const options: image.InitializationOptions = {
        size: imageSize,
        srcPixelFormat: image.PixelMapFormat.RGBA_8888,
        pixelFormat: image.PixelMapFormat.RGBA_8888,
        alphaType: image.AlphaType.UNPREMUL,
        editable: false
      };
      const pixelMap: image.PixelMap = image.createPixelMapSync(buffer, options);
      return BitmapDescriptorFactory.fromPixelMapSync(pixelMap);
    } catch (error) {
      Logger.error('Failed to draw AMap marker icon: ' + color, error);
      return undefined;
    }
  }

  /**
   * 计算圆形边缘的透明度，用于一档抗锯齿。
   *
   * @param distance 像素到圆心的距离
   * @param radius 圆的半径
   * @returns 0~1 的透明度
   */
  private static coverage(distance: number, radius: number): number {
    const edge: number = radius + 0.5 - distance;
    if (edge <= 0) {
      return 0;
    }
    return edge >= 1 ? 1 : edge;
  }

  /**
   * 解析 #RRGGBB 颜色。
   *
   * @param color 颜色字符串
   * @returns [r, g, b]；格式不合法时返回 undefined
   */
  private static parseColor(color: string): number[] | undefined {
    const hex: string = color.startsWith('#') ? color.substring(1) : color;
    if (hex.length !== 6) {
      return undefined;
    }
    const value: number = Number.parseInt(hex, 16);
    if (Number.isNaN(value)) {
      return undefined;
    }
    const red: number = (value >> 16) & 0xFF;
    const green: number = (value >> 8) & 0xFF;
    const blue: number = value & 0xFF;
    return [red, green, blue];
  }

  /**
   * 位图绘制失败时，按状态取高德默认图标的色相。
   *
   * @param status 机巢状态
   * @returns 色相（0~360）
   */
  private static hueOf(status: NestStatus): number {
    if (status === NestStatus.Online) {
      return 120;
    }
    if (status === NestStatus.Charging) {
      return 45;
    }
    if (status === NestStatus.Alarm) {
      return 0;
    }
    return 210;
  }
}