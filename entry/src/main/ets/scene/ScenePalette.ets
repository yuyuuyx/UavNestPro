import { SCENE_ROLE_COUNT, SceneRole } from './SceneModel';

/**
 * 三维白模配色。
 *
 * 白模的关键是「无贴图、只靠明暗表达形体」，因此每个材质只预生成若干档明暗色，
 * 渲染时按面法线与光照方向的点积取档，避免每帧拼颜色字符串。
 */
export class ScenePalette {
  /** 明暗档位数量。 */
  static readonly LEVELS: number = 12;

  /** shades[材质角色][明暗档位]。 */
  shades: string[][] = [];

  /** 画布背景上/下色。 */
  backgroundTop: string = '';
  backgroundBottom: string = '';

  /** 展台接触阴影内圈/外圈色。 */
  shadowInner: string = '';
  shadowOuter: string = '';

  /** 地面标记环颜色。 */
  ringColor: string = '';

  /** 主强调色（灯带、信标）。 */
  accent: string = '';

  /** 是否深色主题，用于动态色阶换算。 */
  private darkMode: boolean = false;

  /** 当前状态灯颜色缓存，避免每帧重建色阶。 */
  private signalHex: string = '';

  /**
   * 设置状态灯颜色（充电 / 急停 / 飞行 / 待机）。
   *
   * 颜色变化时才重建该材质的明暗档位，渲染层每帧调用也几乎没有开销。
   *
   * @param hex 颜色（#RRGGBB）
   */
  setSignalColor(hex: string): void {
    if (hex === this.signalHex) {
      return;
    }
    this.signalHex = hex;
    this.shades[SceneRole.Signal] = ScenePalette.shadesOf(hex, this.darkMode);
  }

  /**
   * 按主题生成色板。
   *
   * @param dark 是否深色主题
   * @param accent 主题强调色
   * @returns 色板
   */
  static of(dark: boolean, accent: string): ScenePalette {
    const palette: ScenePalette = new ScenePalette();
    palette.accent = accent;
    palette.darkMode = dark;
    const base: string[] = ScenePalette.baseColors(dark, accent);
    palette.shades = [];
    for (let role: number = 0; role < SCENE_ROLE_COUNT; role++) {
      // 角色表缺项时退回强调色，避免某个角色没配颜色就整页绘制失败
      const color: string = role < base.length ? base[role] : accent;
      palette.shades.push(ScenePalette.shadesOf(color, dark));
    }
    if (dark) {
      palette.backgroundTop = '#16263C';
      palette.backgroundBottom = '#0B1421';
      palette.shadowInner = 'rgba(0, 0, 0, 0.55)';
      palette.shadowOuter = 'rgba(0, 0, 0, 0)';
      palette.ringColor = accent;
    } else {
      palette.backgroundTop = '#FBFDFF';
      palette.backgroundBottom = '#E6EFF8';
      palette.shadowInner = 'rgba(24, 44, 74, 0.30)';
      palette.shadowOuter = 'rgba(24, 44, 74, 0)';
      palette.ringColor = accent;
    }
    return palette;
  }

  /**
   * 各材质的基础色。
   *
   * @param dark 是否深色主题
   * @param accent 主题强调色
   * @returns 按角色排列的基础色
   */
  private static baseColors(dark: boolean, accent: string): string[] {
    if (dark) {
      return [
        '#22344A', // Body
        '#1B2B3F', // BodyAlt
        '#0C1626', // Dark
        '#293D55', // Hatch
        '#21334A', // HatchAlt
        '#2B3F58', // Platform
        accent, // Accent
        '#31465F', // DroneBody
        '#111B29', // DroneDark
        '#41586F', // DroneArm
        accent, // Beacon
        accent // Signal
      ];
    }
    return [
      '#F2F6FA', // Body
      '#DDE6EF', // BodyAlt
      '#3B4753', // Dark
      '#E8EFF6', // Hatch
      '#CBD6E1', // HatchAlt
      '#D2DCE6', // Platform
      accent, // Accent
      '#F7FAFC', // DroneBody
      '#2F3B47', // DroneDark
      '#9CAAB8', // DroneArm
      accent, // Beacon
      accent // Signal
    ];
  }

  /**
   * 生成一种材质从暗到亮的档位色。
   *
   * @param hex 基础色（#RRGGBB）
   * @param dark 是否深色主题
   * @returns 明暗档位色
   */
  private static shadesOf(hex: string, dark: boolean): string[] {
    const rgb: number[] = ScenePalette.parse(hex);
    const deepen: number = dark ? 0.42 : 0.45;
    const lift: number = dark ? 0.20 : 0.26;
    const shadowR: number = rgb[0] * deepen;
    const shadowG: number = rgb[1] * deepen;
    const shadowB: number = rgb[2] * deepen;
    const lightR: number = rgb[0] + (255 - rgb[0]) * lift;
    const lightG: number = rgb[1] + (255 - rgb[1]) * lift;
    const lightB: number = rgb[2] + (255 - rgb[2]) * lift;
    const result: string[] = [];
    for (let i: number = 0; i < ScenePalette.LEVELS; i++) {
      const t: number = i / (ScenePalette.LEVELS - 1);
      const r: number = Math.round(shadowR + (lightR - shadowR) * t);
      const g: number = Math.round(shadowG + (lightG - shadowG) * t);
      const b: number = Math.round(shadowB + (lightB - shadowB) * t);
      result.push('rgb(' + r.toString() + ',' + g.toString() + ',' + b.toString() + ')');
    }
    return result;
  }

  /**
   * 解析 #RRGGBB。
   *
   * @param hex 颜色
   * @returns [r, g, b]
   */
  private static parse(hex: string): number[] {
    const value: number = Number.parseInt(hex.startsWith('#') ? hex.substring(1) : hex, 16);
    return [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF];
  }

  /**
   * 取某个材质在给定光照下的颜色。
   *
   * @param role 材质角色
   * @param level 明暗档位
   * @returns 颜色字符串
   */
  colorOf(role: number, level: number): string {
    const row: string[] = this.shades[SceneAnchorGuard.role(role)];
    const index: number = Math.max(0, Math.min(ScenePalette.LEVELS - 1, Math.round(level)));
    return row[index];
  }
}

/** 角色下标保护，避免越界。 */
class SceneAnchorGuard {
  /**
   * 收敛角色下标。
   *
   * @param role 角色
   * @returns 合法下标
   */
  static role(role: number): number {
    if (role < 0 || role >= SCENE_ROLE_COUNT) {
      return SceneRole.Body;
    }
    return role;
  }
}