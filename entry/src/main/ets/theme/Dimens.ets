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
  static readonly GAP_MD: number = 12;
  static readonly GAP_LG: number = 16;
  static readonly GAP_XL: number = 20;

  static readonly FONT_CAPTION: number = 10;
  static readonly FONT_SMALL: number = 12;
  static readonly FONT_BODY: number = 14;
  static readonly FONT_TITLE: number = 16;
  static readonly FONT_HEADLINE: number = 22;
  static readonly FONT_DISPLAY: number = 28;

  static readonly ICON_SMALL: number = 18;
  static readonly ICON_MEDIUM: number = 22;
  static readonly ICON_LARGE: number = 28;
  static readonly ICON_BUTTON: number = 42;

  static readonly BUTTON_HEIGHT: number = 50;
  static readonly BUTTON_HEIGHT_COMPACT: number = 38;
  static readonly INPUT_HEIGHT: number = 50;
  static readonly INPUT_HEIGHT_COMPACT: number = 44;
  static readonly SETTING_ROW_HEIGHT: number = 56;
  static readonly HEADER_ACTION_SIZE: number = 42;
  static readonly DOCK_HEIGHT: number = 64;
  static readonly DOCK_BOTTOM_MARGIN: number = 16;
  /** 内容区为悬浮底栏预留的高度。 */
  static readonly CONTENT_BOTTOM_SPACE: number = 104;
  /** 顶部标题区高度。 */
  static readonly HEADER_HEIGHT: number = 72;
  /** 地图默认高度。 */
  static readonly MAP_HEIGHT: number = 440;
  /** 全屏地图机巢列表高度。 */
  static readonly FULLSCREEN_LIST_HEIGHT: number = 246;
  static readonly AVATAR_SIZE: number = 52;
  static readonly BADGE_SIZE: number = 14;
}
