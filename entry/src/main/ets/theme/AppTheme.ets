/**
 * 应用主题。
 *
 * 采用语义化色板（surface / textPrimary / accent 等），界面只依赖语义而不是具体色值，
 * 深色模式与后续品牌换色都只需替换色板。
 */
export enum ThemeMode {
  Light = 'light',
  Dark = 'dark'
}

/** 语义化配色。 */
export class ColorScheme {
  pageBackground: string = '#F4F7FC';
  surface: string = '#FFFFFF';
  surfaceMuted: string = '#F6F9FD';
  surfaceElevated: string = 'rgba(255, 255, 255, 0.94)';
  border: string = '#E5EDF7';
  borderStrong: string = '#DBE6F2';
  divider: string = '#EEF3F9';
  shadow: string = 'rgba(20, 50, 90, 0.10)';

  textPrimary: string = '#17385F';
  textSecondary: string = '#243D5B';
  textTertiary: string = '#8496AD';
  textDisabled: string = '#A4B2C4';

  accent: string = '#2563EB';
  accentSoft: string = '#EEF5FF';
  onAccent: string = '#FFFFFF';

  danger: string = '#D24432';
  dangerSoft: string = '#FFF0EE';
  warning: string = '#A97611';
  warningSoft: string = '#FFF6DF';
  success: string = '#12855C';
  successSoft: string = '#E7F8F0';
  info: string = '#0EA5E9';

  scrim: string = 'rgba(18, 40, 70, 0.36)';
  overlay: string = 'rgba(255, 255, 255, 0.92)';
  /** 高斯模糊面板底色。 */
  glass: string = 'rgba(255, 255, 255, 0.30)';
  glassBorder: string = 'rgba(255, 255, 255, 0.72)';
  glassRow: string = 'rgba(255, 255, 255, 0.62)';
  barBackground: string = 'rgba(255, 255, 255, 0.94)';
  tabInactive: string = '#93A5B9';
  /** 底部页签选中态底色：需要比 accentSoft 更明显，避免在悬浮底栏上看不清。 */
  tabSelected: string = '#D5E5FF';
  inputBackground: string = '#F6F9FD';
  placeholder: string = '#A4B2C4';
  toastBackground: string = 'rgba(15, 23, 42, 0.92)';
  toastText: string = '#FFFFFF';

  statusOnline: string = '#22C55E';
  statusOnlineSoft: string = '#E7F8F0';
  statusAlarm: string = '#EF4444';
  statusAlarmSoft: string = '#FFF0EE';
  statusCharging: string = '#F59E0B';
  statusChargingSoft: string = '#FFF6DF';
  statusOffline: string = '#94A3B8';
  statusOfflineSoft: string = '#EEF1F5';

  mapLand: string = '#EEF4FA';
  mapWater: string = '#CFE4F3';
  mapRoad: string = '#FFFFFF';
  mapPark: string = '#D6EBD8';

  iconBlue: string = '#2563EB';
  iconIndigo: string = '#4F46E5';
  iconGreen: string = '#059669';
  iconCyan: string = '#0891B2';
  iconViolet: string = '#7C3AED';
  iconSky: string = '#0EA5E9';
  iconRed: string = '#DC2626';
  iconSlate: string = '#64748B';
  avatarGradientStart: string = '#4C8DF6';
  avatarGradientEnd: string = '#2563EB';
  sensorViolet: string = '#7C3AED';

  /** 首页浅蓝渐变背景。 */
  homeBackgroundTop: string = '#EAF4FF';
  homeBackgroundBottom: string = '#F8FBFF';
  /** 首页玻璃卡片。 */
  homeGlass: string = 'rgba(255, 255, 255, 0.72)';
  homeGlassBorder: string = 'rgba(255, 255, 255, 0.88)';
  /** 首页卡片上的图标底座。 */
  homeChip: string = 'rgba(255, 255, 255, 0.66)';
  homeHeroScrim: string = 'rgba(8, 32, 66, 0.72)';
  /** 统计卡图标强调色。 */
  statBlueAccent: string = '#2563EB';
  statGreenAccent: string = '#16A34A';
  statRedAccent: string = '#EF4444';
  statAmberAccent: string = '#F59E0B';
  /** 统计卡渐变底色。 */
  statBlueStart: string = '#E9F2FF';
  statBlueEnd: string = '#D7E7FF';
  statGreenStart: string = '#E8F9F1';
  statGreenEnd: string = '#D3F2E3';
  statRedStart: string = '#FFF1F1';
  statRedEnd: string = '#FFE0E0';
  statAmberStart: string = '#FFF7E8';
  statAmberEnd: string = '#FFEAC4';

  /** 环境监测卡片：玻璃渐变底与四项指标色。 */
  envCardStart: string = 'rgba(233, 243, 255, 0.94)';
  envCardEnd: string = 'rgba(249, 252, 255, 0.84)';
  envTempAccent: string = '#F97316';
  envHumidityAccent: string = '#3B82F6';
  envLightAccent: string = '#F59E0B';
  envBatteryAccent: string = '#10B981';
}

function createDarkScheme(): ColorScheme {
  const scheme: ColorScheme = new ColorScheme();
  scheme.pageBackground = '#0F1A2B';
  scheme.surface = '#1A2940';
  scheme.surfaceMuted = '#22344C';
  scheme.surfaceElevated = 'rgba(26, 41, 64, 0.96)';
  scheme.border = '#34475F';
  scheme.borderStrong = '#3D5470';
  scheme.divider = '#2D3E56';
  scheme.shadow = 'rgba(0, 0, 0, 0.45)';

  scheme.textPrimary = '#E8F0FA';
  scheme.textSecondary = '#DCE8F6';
  scheme.textTertiary = '#94A8C0';
  scheme.textDisabled = '#7B8EA6';

  scheme.accent = '#3B82F6';
  scheme.accentSoft = '#22344C';

  scheme.danger = '#F87171';
  scheme.dangerSoft = 'rgba(248, 113, 113, 0.16)';
  scheme.warning = '#E0A419';
  scheme.warningSoft = 'rgba(224, 164, 25, 0.18)';
  scheme.success = '#34D399';
  scheme.successSoft = 'rgba(52, 211, 153, 0.16)';
  scheme.info = '#22D3EE';

  scheme.scrim = 'rgba(0, 0, 0, 0.55)';
  scheme.overlay = 'rgba(17, 28, 46, 0.96)';
  scheme.glass = 'rgba(18, 30, 48, 0.34)';
  scheme.glassBorder = 'rgba(130, 152, 178, 0.26)';
  scheme.glassRow = 'rgba(32, 48, 70, 0.62)';
  scheme.barBackground = 'rgba(26, 41, 64, 0.94)';
  scheme.tabInactive = '#8398B3';
  scheme.tabSelected = '#2A4A73';
  scheme.inputBackground = '#22344C';
  scheme.placeholder = '#7B8EA6';
  scheme.toastBackground = 'rgba(226, 232, 240, 0.94)';
  scheme.toastText = '#0F172A';

  scheme.statusOnline = '#34D399';
  scheme.statusOnlineSoft = 'rgba(52, 211, 153, 0.16)';
  scheme.statusAlarm = '#F87171';
  scheme.statusAlarmSoft = 'rgba(248, 113, 113, 0.16)';
  scheme.statusCharging = '#FBBF24';
  scheme.statusChargingSoft = 'rgba(224, 164, 25, 0.18)';
  scheme.statusOffline = '#94A3B8';
  scheme.statusOfflineSoft = 'rgba(148, 163, 184, 0.16)';

  scheme.mapLand = '#16273D';
  scheme.mapWater = '#1D3350';
  scheme.mapRoad = '#24405F';
  scheme.mapPark = '#1E3A2F';

  // 首页是卡片式监控大屏：深色模式下必须同步替换玻璃卡、统计卡渐变与图标色，
  // 否则浅色卡片上的浅色文字会失去可读性。
  scheme.homeBackgroundTop = '#0F1A2B';
  scheme.homeBackgroundBottom = '#0B1420';
  scheme.homeGlass = 'rgba(30, 46, 68, 0.78)';
  scheme.homeGlassBorder = 'rgba(120, 145, 175, 0.22)';
  scheme.homeChip = 'rgba(255, 255, 255, 0.10)';
  scheme.homeHeroScrim = 'rgba(4, 14, 28, 0.78)';
  scheme.statBlueAccent = '#60A5FA';
  scheme.statGreenAccent = '#34D399';
  scheme.statRedAccent = '#F87171';
  scheme.statAmberAccent = '#FBBF24';
  scheme.statBlueStart = '#16294A';
  scheme.statBlueEnd = '#1B3557';
  scheme.statGreenStart = '#12352C';
  scheme.statGreenEnd = '#174437';
  scheme.statRedStart = '#3A1F26';
  scheme.statRedEnd = '#4A242C';
  scheme.statAmberStart = '#3A2E17';
  scheme.statAmberEnd = '#4A3A1D';

  scheme.envCardStart = 'rgba(28, 47, 74, 0.94)';
  scheme.envCardEnd = 'rgba(21, 37, 59, 0.88)';
  scheme.envTempAccent = '#FB923C';
  scheme.envHumidityAccent = '#60A5FA';
  scheme.envLightAccent = '#FBBF24';
  scheme.envBatteryAccent = '#34D399';
  return scheme;
}

const LIGHT_SCHEME: ColorScheme = new ColorScheme();
const DARK_SCHEME: ColorScheme = createDarkScheme();

/**
 * 按主题取色板。
 *
 * @param mode 主题模式
 * @returns 对应色板
 */
export function schemeOf(mode: ThemeMode): ColorScheme {
  return mode === ThemeMode.Dark ? DARK_SCHEME : LIGHT_SCHEME;
}

/**
 * 将持久化的字符串还原为枚举。
 *
 * @param raw 原始字符串
 * @returns 主题模式
 */
export function themeModeOf(raw: string): ThemeMode {
  return raw === ThemeMode.Dark ? ThemeMode.Dark : ThemeMode.Light;
}
