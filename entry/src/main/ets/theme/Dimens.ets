/**
 * 视觉尺寸常量。
 *
 * 所有间距、圆角、字号集中定义，避免布局代码出现魔法数字。
 */
export class Dimens {
  /** 页面左右留白。 */
  static readonly PAGE_HORIZONTAL: number = 20;
  /** 卡片内边距。 */
  static readonly CARD_PADDING: number = 16;
  /** 卡片圆角。 */
  static readonly CARD_RADIUS: number = 18;
  /** 小圆角。 */
  static readonly RADIUS_SMALL: number = 10;
  /** 中圆角。 */
  static readonly RADIUS_MEDIUM: number = 14;
  /** 胶囊圆角。 */
  static readonly RADIUS_PILL: number = 24;

  static readonly GAP_XS: number = 4;
  static readonly GAP_SM: number = 8;
  /** 页面标题栏与首屏内容之间的统一间距。 */
  static readonly HEADER_CONTENT_GAP: number = 20;
  /** 滚动阻尼：数值越大，松手后减速越快。 */
  static readonly SCROLL_FRICTION: number = 0.82;
  /** 最大抛掷速度，保留长距离惯性又不至于滑得太远。 */
  static readonly FLING_SPEED_LIMIT: number = 8000;
  static readonly GAP_MD: number = 12;
  static readonly GAP_LG: number = 16;
  static readonly GAP_XL: number = 20;

  static readonly FONT_CAPTION: number = 10;
  static readonly FONT_SMALL: number = 12;
  static readonly FONT_BODY: number = 14;
  static readonly FONT_TITLE: number = 16;

  static readonly ICON_SMALL: number = 18;
  static readonly ICON_MEDIUM: number = 22;
  static readonly ICON_BUTTON: number = 42;

  static readonly BUTTON_HEIGHT: number = 50;
  static readonly BUTTON_HEIGHT_COMPACT: number = 38;
  static readonly INPUT_HEIGHT: number = 50;
  static readonly INPUT_HEIGHT_COMPACT: number = 44;
  static readonly SETTING_ROW_HEIGHT: number = 56;
  static readonly HEADER_ACTION_SIZE: number = 42;
  static readonly DOCK_BOTTOM_MARGIN: number = 16;
  /** 内容区为悬浮底栏预留的高度。 */
  static readonly CONTENT_BOTTOM_SPACE: number = 104;
  /** 地图默认高度。 */
  static readonly MAP_HEIGHT: number = 440;
  /** 全屏地图机巢列表高度。 */
  static readonly FULLSCREEN_LIST_HEIGHT: number = 246;
  static readonly AVATAR_SIZE: number = 52;
  static readonly BADGE_SIZE: number = 14;

  /** 首页 Banner 高度（宽屏 / 窄屏）。 */
  static readonly HOME_BANNER_WIDE: number = 240;
  static readonly HOME_BANNER_NARROW: number = 190;
  /** 首页大卡片圆角。 */
  static readonly HOME_CARD_RADIUS: number = 22;
  /** 首页区块间距。 */
  static readonly HOME_SECTION_GAP: number = 16;
  /** 首页统计卡高度。 */
  static readonly HOME_STAT_HEIGHT: number = 104;
}
