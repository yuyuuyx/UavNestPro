import { AmapConfig } from '../../common/AmapConfig';
import {
  formatReading,
  lidText
} from '../../common/Formatters';
import { AppStrings } from '../../localization/AppStrings';
import { TextId } from '../../localization/TextId';
import { Nest, NestStatus } from '../../model/Nest';
import { LocateResult, MapCameraController } from '../../viewmodel/MapCameraController';
import { MapMarker, projectNests } from '../../viewmodel/MapProjection';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { statusStyleOf } from '../../theme/StatusStyles';
import { StatusChip } from '../../components/StatusChip';
import { AmapMapView } from './AmapMapView';

/**
 * 地图页。
 *
 * 配置了高德 Key 时使用高德地图真实底图与原生标记；未配置时回退到内置示意地图，
 * 保证在未接入 Key 的环境（如演示包）里地图依然可用。
 */
@Component
export struct MapTab {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop nests: Nest[] = [];
  /** 状态栏安全区高度，全屏地图用来避开系统栏。 */
  @Prop topInset: number = 0;
  /** 底部导航条安全区高度。 */
  @Prop bottomInset: number = 0;
  onOpenDetail: (nestId: string) => void = () => {
  };
  onToast: (message: string) => void = () => {
  };

  @State private selectedId: string = '';
  /** 是否处于全屏地图。 */
  @State private fullscreen: boolean = false;
  /** 是否使用卫星底图。 */
  @State private satellite: boolean = false;
  /** 全屏地图的机巢列表是否展开。 */
  @State private listExpanded: boolean = true;

  /** 高德地图相机句柄，示意地图模式下不会被使用。 */
  private camera: MapCameraController = new MapCameraController();

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  /** 是否启用高德地图（取决于 Key 是否已配置）。 */
  private usingAmap(): boolean {
    return AmapConfig.isConfigured();
  }

  private selectedNest(): Nest | null {
    for (const nest of this.nests) {
      if (nest.id === this.selectedId) {
        return nest;
      }
    }
    return null;
  }

  /** 复位到全部机巢；高德地图未就绪或示意地图模式下给出提示。 */
  private recenterMap(): void {
    if (this.usingAmap() && this.camera.ready) {
      this.camera.recenter();
      return;
    }
    this.onToast(AppStrings.text(this.usingAmap() ? TextId.MapLoading : TextId.MapRecenter));
  }

  /** 放大一级。 */
  private zoomInMap(): void {
    if (this.usingAmap() && this.camera.ready) {
      this.camera.zoomIn();
      return;
    }
    this.onToast(AppStrings.text(this.usingAmap() ? TextId.MapLoading : TextId.MapZoomIn));
  }

  /** 缩小一级。 */
  private zoomOutMap(): void {
    if (this.usingAmap() && this.camera.ready) {
      this.camera.zoomOut();
      return;
    }
    this.onToast(AppStrings.text(this.usingAmap() ? TextId.MapLoading : TextId.MapZoomOut));
  }

  /** 定位到设备当前位置。 */
  private locateMe(): void {
    if (this.usingAmap() && this.camera.ready) {
      this.camera.locate();
      return;
    }
    this.onToast(AppStrings.text(this.usingAmap() ? TextId.MapLoading : TextId.MapLocateUnavailable));
  }

  /**
   * 切换卫星图：保持当前相机位置，仅替换底图样式。
   */
  private toggleSatellite(): void {
    if (!this.usingAmap()) {
      return;
    }
    this.satellite = !this.satellite;
    this.onToast(AppStrings.text(this.satellite ? TextId.MapSatelliteOn : TextId.MapSatelliteOff));
  }

  /**
   * 定位结果提示：成功时地图已经移动，不再打扰用户。
   *
   * @param result 定位结果
   */
  private handleLocateResult(result: LocateResult): void {
    if (result === LocateResult.Success) {
      return;
    }
    this.onToast(AppStrings.text(result === LocateResult.Denied ? TextId.MapLocateDenied : TextId.MapLocateFailed));
  }

  /** 选中机巢：高德地图模式下同时把相机移到该机巢。 */
  private selectNest(nestId: string): void {
    this.selectedId = nestId;
    if (this.usingAmap() && this.camera.ready) {
      this.camera.focus(nestId);
    }
  }

  @Builder
  mapDecoration() {
    Row()
      .width('90%')
      .height(70)
      .borderRadius(40)
      .backgroundColor(this.scheme().mapWater)
      .rotate({ angle: -12 })
      .position({ x: '-15%', y: '58%' })
    Row()
      .width('120%')
      .height(12)
      .backgroundColor(this.scheme().mapRoad)
      .rotate({ angle: 7 })
      .position({ x: '-10%', y: '28%' })
    Row()
      .width('120%')
      .height(9)
      .backgroundColor(this.scheme().mapRoad)
      .rotate({ angle: -5 })
      .position({ x: '-10%', y: '72%' })
    Row()
      .width(11)
      .height('120%')
      .backgroundColor(this.scheme().mapRoad)
      .rotate({ angle: 4 })
      .position({ x: '24%', y: '-10%' })
    Row()
      .width(8)
      .height('120%')
      .backgroundColor(this.scheme().mapRoad)
      .rotate({ angle: -3 })
      .position({ x: '68%', y: '-10%' })
    Row()
      .width('28%')
      .height('18%')
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .backgroundColor(this.scheme().mapPark)
      .position({ x: '8%', y: '8%' })
    Row()
      .width('22%')
      .height('20%')
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .backgroundColor(this.scheme().mapPark)
      .position({ x: '70%', y: '70%' })
  }

  @Builder
  markerItem(marker: MapMarker) {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Row()
          .width(16)
          .height(16)
          .borderRadius(8)
          .backgroundColor(statusStyleOf(marker.nest.status, this.scheme()).foreground)
          .shadow({ radius: 4, color: this.scheme().shadow, offsetX: 0, offsetY: 2 })
        Row()
          .width(5)
          .height(5)
          .borderRadius(3)
          .backgroundColor(Color.White)
      }
      .width(16)
      .height(16)

      Text(marker.nest.name)
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.scheme().textSecondary)
        .textAlign(TextAlign.Center)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 2 })
    }
    .width(110)
    .alignItems(HorizontalAlign.Center)
    .position({ x: marker.leftPercent.toString() + '%', y: marker.topPercent.toString() + '%' })
    .translate({ x: -55, y: -8 })
    .onClick(() => this.selectNest(marker.nest.id))
  }

  @Builder
  mapAction(symbol: Resource, action: () => void) {
    Stack({ alignContent: Alignment.Center }) {
      SymbolGlyph(symbol)
        .fontSize(Dimens.FONT_BODY)
        .fontColor([this.scheme().textSecondary])
    }
    .width(28)
    .height(28)
    .borderRadius(Dimens.RADIUS_SMALL)
    .backgroundColor(this.scheme().surfaceElevated)
    .border({ width: 1, color: this.scheme().border })
    .onClick(action)
  }

  /**
   * 带选中态的地图开关按钮，用于卫星图切换。
   *
   * @param symbol 图标
   * @param active 是否处于开启状态
   * @param action 点击回调
   */
  @Builder
  mapToggle(symbol: Resource, active: boolean, action: () => void) {
    Stack({ alignContent: Alignment.Center }) {
      SymbolGlyph(symbol)
        .fontSize(Dimens.FONT_BODY)
        .fontColor([active ? this.scheme().onAccent : this.scheme().textSecondary])
    }
    .width(28)
    .height(28)
    .borderRadius(Dimens.RADIUS_SMALL)
    .backgroundColor(active ? this.scheme().accent : this.scheme().surfaceElevated)
    .border({ width: 1, color: active ? this.scheme().accent : this.scheme().border })
    .onClick(action)
  }

  @Builder
  legendItem(status: NestStatus, label: string) {
    Row({ space: Dimens.GAP_XS }) {
      Row()
        .width(6)
        .height(6)
        .borderRadius(3)
        .backgroundColor(statusStyleOf(status, this.scheme()).foreground)
      Text(label)
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
    }
  }

  /**
   * 地图图层：配置了高德 Key 时用真实底图，否则用内置示意地图。
   *
   * @param radius 圆角，全屏地图传 0
   */
  @Builder
  mapLayer(radius: number) {
    if (this.usingAmap()) {
      AmapMapView({
        nests: this.nests,
        satellite: this.satellite,
        controller: this.camera,
        onSelect: (nestId: string) => this.selectedId = nestId,
        onLocateResult: (result: LocateResult) => this.handleLocateResult(result)
      })
        .width('100%')
        .height('100%')
        .borderRadius(radius)
        .clip(radius > 0)
    } else {
      this.mapDecoration()

      ForEach(projectNests(this.nests), (marker: MapMarker) => {
        this.markerItem(marker)
      }, (marker: MapMarker) => marker.nest.id + '_' + marker.nest.status.toString() + '_' +
        marker.leftPercent.toString() + '_' + marker.topPercent.toString())
    }
  }

  /**
   * 地图右侧悬浮按钮。
   *
   * @param showFullscreen 是否显示全屏切换按钮
   * @param top 距地图顶部的距离（vp）
   */
  @Builder
  mapControls(showFullscreen: boolean, top: number) {
    Column({ space: 6 }) {
      if (showFullscreen) {
        this.mapAction($r('sys.symbol.arrow_up_left_and_arrow_down_right'), () => this.fullscreen = true)
      }
      if (this.usingAmap()) {
        this.mapToggle($r('sys.symbol.satellite'), this.satellite, () => this.toggleSatellite())
      }
      this.mapAction($r('sys.symbol.scope'), () => this.locateMe())
      this.mapAction($r('sys.symbol.location_up'), () => this.recenterMap())
      this.mapAction($r('sys.symbol.plus'), () => this.zoomInMap())
      this.mapAction($r('sys.symbol.minus'), () => this.zoomOutMap())
    }
    .position({ x: '86%', y: top })
  }

  /**
   * 全屏地图内容：地图铺满窗口，顶部退出入口与悬浮按钮，底部毛玻璃机巢列表。
   */
  @Builder
  fullscreenMap() {
    Stack({ alignContent: Alignment.Bottom }) {
      this.mapLayer(0)

      Row({ space: Dimens.GAP_SM }) {
        this.mapAction($r('sys.symbol.arrow_down_right_and_arrow_up_left'), () => this.fullscreen = false)
        Text(AppStrings.text(TextId.TitleMap))
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textSecondary)
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .borderRadius(Dimens.RADIUS_SMALL)
          .backgroundColor(this.scheme().overlay)
          .border({ width: 1, color: this.scheme().border })
      }
      .position({ x: 16, y: this.topInset + 12 })

      this.mapControls(false, this.topInset + 76)

      Column({ space: Dimens.GAP_SM }) {
        if (this.selectedNest() !== null) {
          this.popup(this.selectedNest() as Nest)
        }
        this.fullscreenNestList()
      }
      .width('100%')
      .padding({ left: 12, right: 12, bottom: this.bottomInset + 24 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.scheme().mapLand)
  }

  /**
   * 全屏地图底部的机巢列表：毛玻璃面板，可展开 / 收起。
   */
  @Builder
  fullscreenNestList() {
    Column() {
      Row({ space: Dimens.GAP_SM }) {
        SymbolGlyph($r('sys.symbol.list_bullet'))
          .fontSize(Dimens.FONT_BODY)
          .fontColor([this.scheme().accent])
        Text(AppStrings.text(TextId.MapNestList))
          .fontSize(Dimens.FONT_TITLE)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .layoutWeight(1)
        Text(AppStrings.format(TextId.MapNestCount, this.nests.length.toString()))
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
        SymbolGlyph(this.listExpanded ? $r('sys.symbol.chevron_down') : $r('sys.symbol.chevron_up'))
          .fontSize(Dimens.FONT_SMALL)
          .fontColor([this.scheme().textTertiary])
      }
      .width('100%')
      .padding({ left: Dimens.GAP_MD, right: Dimens.GAP_MD, top: 12, bottom: 12 })
      .onClick(() => this.listExpanded = !this.listExpanded)

      if (this.listExpanded) {
        if (this.nests.length === 0) {
          Text(AppStrings.text(TextId.MapNestListEmpty))
            .width('100%')
            .fontSize(Dimens.FONT_SMALL)
            .fontColor(this.scheme().textTertiary)
            .textAlign(TextAlign.Center)
            .padding({ top: Dimens.GAP_LG, bottom: Dimens.GAP_LG })
        } else {
          List({ space: Dimens.GAP_SM }) {
            ForEach(this.nests, (nest: Nest) => {
              ListItem() {
                this.overlayNestRow(nest)
              }
            }, (nest: Nest) => 'overlay_' + nest.id + '_' + nest.status.toString())
          }
          .width('100%')
          .height(Dimens.FULLSCREEN_LIST_HEIGHT)
          .padding({ left: Dimens.GAP_MD, right: Dimens.GAP_MD, bottom: Dimens.GAP_SM })
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
        }
      }
    }
    .width('100%')
    .borderRadius(Dimens.CARD_RADIUS)
    .backgroundEffect({
      radius: 36,
      saturation: 1.2,
      brightness: 1.0,
      color: this.scheme().glass
    })
    .border({ width: 1, color: this.scheme().glassBorder })
    .shadow({ radius: 18, color: this.scheme().shadow, offsetX: 0, offsetY: 8 })
    .clip(true)
  }

  /**
   * 毛玻璃列表中的机巢行。
   *
   * @param nest 机巢
   */
  @Builder
  overlayNestRow(nest: Nest) {
    Row({ space: Dimens.GAP_SM }) {
      Column() {
        Text(nest.name)
          .width('100%')
          .fontSize(Dimens.FONT_SMALL)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.scheme().textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(nest.address)
          .width('100%')
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().textTertiary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      StatusChip({ status: nest.status })
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 10, bottom: 10 })
    .borderRadius(Dimens.RADIUS_SMALL)
    .backgroundColor(this.selectedId === nest.id ? this.scheme().accentSoft : this.scheme().glassRow)
    .border({
      width: 1,
      color: this.selectedId === nest.id ? this.scheme().accent : this.scheme().border
    })
    .onClick(() => this.selectNest(nest.id))
  }

  build() {
    Column() {
      Stack({ alignContent: Alignment.Bottom }) {
        Stack({ alignContent: Alignment.TopStart }) {
          if (!this.fullscreen) {
            this.mapLayer(Dimens.RADIUS_MEDIUM)
          }

          this.mapControls(true, 10)
        }
        .width('100%')
        .height('100%')
        .clip(true)

        if (this.selectedNest() !== null) {
          this.popup(this.selectedNest() as Nest)
        }
      }
      .width('100%')
      .height(Dimens.MAP_HEIGHT)
      .borderRadius(Dimens.RADIUS_MEDIUM)
      .border({ width: 1, color: this.scheme().border })
      .backgroundColor(this.scheme().mapLand)
      .margin({ top: Dimens.GAP_MD })

      Row() {
        this.legendItem(NestStatus.Online, AppStrings.text(TextId.MapLegendOnline))
        this.legendItem(NestStatus.Alarm, AppStrings.text(TextId.MapLegendAlarm))
        this.legendItem(NestStatus.Charging, AppStrings.text(TextId.MapLegendCharging))
        this.legendItem(NestStatus.Offline, AppStrings.text(TextId.MapLegendOffline))
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .margin({ top: Dimens.GAP_MD, bottom: Dimens.GAP_LG })

      Text(AppStrings.text(TextId.MapNearby))
        .width('100%')
        .fontSize(Dimens.FONT_SMALL)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.scheme().textSecondary)
        .margin({ bottom: Dimens.GAP_SM })

      Column({ space: Dimens.GAP_SM }) {
        ForEach(this.nests, (nest: Nest) => {
          Row() {
            Column() {
              Text(nest.name)
                .fontSize(Dimens.FONT_SMALL)
                .fontColor(this.scheme().textSecondary)
              Text(nest.address)
                .fontSize(Dimens.FONT_CAPTION)
                .fontColor(this.scheme().textTertiary)
                .margin({ top: 3 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            StatusChip({ status: nest.status })
          }
          .width('100%')
          .padding({ left: Dimens.GAP_MD, right: Dimens.GAP_MD, top: 10, bottom: 10 })
          .borderRadius(Dimens.RADIUS_SMALL)
          .backgroundColor(this.scheme().surface)
          .border({ width: 1, color: this.scheme().border })
          .onClick(() => this.selectNest(nest.id))
        }, (nest: Nest) => 'nearby_' + nest.id + '_' + nest.status.toString())
      }
      .width('100%')

      Text(AppStrings.text(this.usingAmap() ? TextId.MapAmapNote : TextId.MapNote))
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .textAlign(TextAlign.Center)
        .lineHeight(16)
        .margin({ top: Dimens.GAP_MD })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .bindContentCover(this.fullscreen, this.fullscreenMap(), {
      modalTransition: ModalTransition.NONE,
      onDisappear: () => {
        this.fullscreen = false;
      }
    })
  }

  @Builder
  popup(nest: Nest) {
    Column() {
      Row() {
        Text(nest.name)
          .fontSize(Dimens.FONT_SMALL)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
          .layoutWeight(1)
        StatusChip({ status: nest.status })
      }
      .width('100%')

      Text(nest.address + ' · ' + formatReading(nest.temperature, 1) + '℃ · ' +
        AppStrings.text(TextId.DetailSensorLid) + ' ' + lidText(nest.lid))
        .width('100%')
        .fontSize(Dimens.FONT_CAPTION)
        .fontColor(this.scheme().textTertiary)
        .margin({ top: 5 })

      Row() {
        Text(AppStrings.text(TextId.MapViewDetail))
          .fontSize(Dimens.FONT_CAPTION)
          .fontColor(this.scheme().onAccent)
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .borderRadius(8)
          .backgroundColor(this.scheme().accent)
          .onClick(() => this.onOpenDetail(nest.id))
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .margin({ top: Dimens.GAP_SM })
    }
    .width('100%')
    .padding(Dimens.GAP_MD)
    .borderRadius(Dimens.RADIUS_MEDIUM)
    .backgroundColor(this.scheme().overlay)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 16, color: this.scheme().shadow, offsetX: 0, offsetY: 6 })
    // 高德要求 Logo 常驻可见，启用高德地图时抬高弹卡，避免完全遮挡左下角 Logo。
    .margin({ left: 10, right: 10, bottom: this.usingAmap() ? 28 : 10 })
  }
}
