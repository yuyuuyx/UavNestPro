import { AmapConfig } from '../../common/AmapConfig';
import { display } from '@kit.ArkUI';
import { Nest, NestStatus } from '../../model/Nest';
import { LocateResult, MapCameraController } from '../../viewmodel/MapCameraController';
import { MapMarker, projectNests } from '../../viewmodel/MapProjection';
import { Dimens } from '../../theme/Dimens';
import { ThemeMode, ColorScheme, schemeOf, themeModeOf } from '../../theme/AppTheme';
import { statusStyleOf } from '../../theme/StatusStyles';
import { NearbyNestCard } from '../../components/NearbyNestCard';
import { AmapMapView } from './AmapMapView';
import { NestCardStack } from './NestCardStack';

/** 地图左侧状态筛选。 */
enum MapFilter {
  All = 0,
  Online = 1,
  Charging = 2,
  Alarm = 3,
  Offline = 4
}

/**
 * 地图页。
 *
 * 配置了高德 Key 时使用高德地图真实底图与原生标记；未配置时回退到内置示意地图。
 * 左侧为状态筛选轨道，右侧为地图控制，底部为当前选中机巢卡与「查看全部机巢」入口。
 */
@Component
export struct MapTab {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  @Prop @Watch('onNestsChanged') nests: Nest[] = [];
  /** 地图页常用机巢 ID。 */
  @Prop favoriteIds: string[] = [];
  /** 状态栏 / 挖孔避让高度。 */
  @StorageProp('safeAreaTop') topInset: number = 0;
  /** 底部手势区避让高度。 */
  @StorageProp('safeAreaBottom') bottomInset: number = 0;
  onOpenDetail: (nestId: string) => void = () => {
  };
  onToast: (message: string) => void = () => {
  };
  onOpenNestList: () => void = () => {
  };
  /** 打开设备列表并进入点击添加常用模式。 */
  onAddFavorite: () => void = () => {
  };
  /** 当前是否处于选中页签。 */
  @Prop @Watch('onActiveChanged') active: boolean = false;
  /** 本次切换是否播放卡片入场动画；滑动切换时为 false。 */
  @StorageLink('revealAnimate') animateReveal: boolean = true;
  /** 页签切换令牌，变化时触发方向性分段入场。 */
  @Prop @Watch('onRevealTokenChanged') revealToken: number = 0;
  /** 页签切换方向：1 = 从左进入，-1 = 从右进入。 */
  @Prop revealDirection: number = 0;

  @State private revealStage: number = 0;
  @State private entranceDirection: number = 0;
  /** 地图标记逐个弹出的进度。 */
  @State private markerStage: number = 0;
  /** 附近机巢卡片入场完成令牌，驱动卡片内图标加载。 */
  @State private cardToken: number = 0;
  /** 地图卡入场完成令牌，驱动原生地图标记逐个出现。 */
  @State private markerToken: number = 0;
  private revealTimers: number[] = [];
  private markerTimers: number[] = [];
  private hasAppeared: boolean = false;

  @State private selectedId: string = '';
  @State private filter: MapFilter = MapFilter.All;
  /** 是否使用卫星底图；未配置高德 Key 时回退到本地示意地图。 */
  @State private satellite: boolean = false;
  /** 是否处于全屏地图。 */
  @State private fullscreen: boolean = false;
  /** 是否正在拖动全屏底部的卡片堆叠；拖动期间暂时关闭地图平移手势。 */
  @State private stackDragging: boolean = false;
  /** 堆叠卡排序参考点：地图中心（随高德相机移动更新，仅用于距离显示与打开全屏时的初始排序）。 */
  @State private centerLat: number = 34.3268;
  @State private centerLng: number = 108.9465;

  private camera: MapCameraController = new MapCameraController();
  private mapWidth: number = 0;
  private mapHeight: number = 0;
  private filteredCacheKey: string = '';
  private filteredCache: Nest[] = [];
  /** 默认地图卡片高度：约为屏幕高度的一半。 */
  @State private cardHeight: number = 320;

  aboutToAppear(): void {
    this.ensureSelection();
    try {
      const screen: display.Display = display.getDefaultDisplaySync();
      const heightVp: number = this.getUIContext().px2vp(screen.height);
      this.cardHeight = Math.max(280, Math.round(heightVp * 0.46));
    } catch (error) {
      this.cardHeight = 320;
    }
    if (this.active) {
      this.startReveal(this.revealDirection, 0);
    }
    this.hasAppeared = true;
  }

  aboutToDisappear(): void {
    for (const timer of this.revealTimers) {
      clearTimeout(timer);
    }
    this.revealTimers = [];
    for (const timer of this.markerTimers) {
      clearTimeout(timer);
    }
    this.markerTimers = [];
  }

  private onActiveChanged(): void {
    if (!this.active) {
      this.cancelReveal();
      this.revealStage = 6;
      return;
    }
    if (!this.hasAppeared) {
      return;
    }
    if (!this.animateReveal) {
      this.cancelReveal();
      this.revealStage = 6;
      this.markerStage = 999;
      this.cardToken += 1;
      return;
    }
    setTimeout(() => {
      if (this.active) {
        this.startReveal(this.revealDirection, 40);
      }
    }, 0);
  }

  private cancelReveal(): void {
    for (const timer of this.revealTimers) {
      clearTimeout(timer);
    }
    this.revealTimers = [];
  }

  private onRevealTokenChanged(): void {
    if (!this.active) {
      return;
    }
    setTimeout(() => {
      if (this.active) {
        this.startReveal(this.revealDirection, 40);
      }
    }, 0);
  }

  private startReveal(direction: number, delay: number): void {
    for (const timer of this.revealTimers) {
      clearTimeout(timer);
    }
    this.revealTimers = [];
    this.entranceDirection = direction;
    this.revealStage = 0;
    const step: number = direction === 0 ? 110 : 80;
    for (let index = 1; index <= 3; index += 1) {
      const timer: number = setTimeout(() => {
        this.getUIContext().animateTo({ duration: 300, curve: Curve.FastOutSlowIn }, () => {
          this.revealStage = index;
        });
      if (index === 1) {
          this.revealTimers.push(setTimeout(() => {
            this.startMarkerReveal();
            this.markerToken += 1;
          }, 300));
        } else if (index === 2) {
          this.revealTimers.push(setTimeout(() => {
            this.cardToken += 1;
          }, 300));
        }
      }, delay + index * step);
      this.revealTimers.push(timer);
    }
  }

  private revealVisible(index: number): boolean {
    return this.revealStage > index;
  }

  private revealOpacity(index: number): number {
    return this.revealVisible(index) ? 1 : 0;
  }

  private revealOffsetX(index: number): number {
    if (this.entranceDirection === 0 || this.revealVisible(index)) {
      return 0;
    }
    return this.entranceDirection > 0 ? -26 : 26;
  }

  private revealOffsetY(index: number): number {
    if (this.entranceDirection !== 0) {
      return 0;
    }
    return this.revealVisible(index) ? 0 : 24;
  }

  private revealScale(index: number): number {
    return this.revealVisible(index) ? 1 : 0.97;
  }

  /** 地图标记按数据顺序逐个缩放出现。 */
  private startMarkerReveal(): void {
    for (const timer of this.markerTimers) {
      clearTimeout(timer);
    }
    this.markerTimers = [];
    this.markerStage = 0;
    const count: number = this.filteredNests().length;
    for (let index = 1; index <= count; index += 1) {
      const timer: number = setTimeout(() => {
        this.getUIContext().animateTo({ duration: 300, curve: Curve.FastOutSlowIn }, () => {
          this.markerStage = index;
        });
      }, index * 100);
      this.markerTimers.push(timer);
    }
  }

  private markerVisible(index: number): boolean {
    return this.markerStage > index;
  }

  private markerScale(index: number): number {
    return this.markerVisible(index) ? 1 : 0.55;
  }

  private markerOpacity(index: number): number {
    return this.markerVisible(index) ? 1 : 0;
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private usingAmap(): boolean {
    return AmapConfig.isConfigured();
  }

  /**
   * 当前筛选下可见的机巢：充电中归入在线。
   *
   * 结果做一次缓存，避免每次构建都返回新数组导致高德标记反复重建。
   *
   * @returns 可见机巢
   */
  private filteredNests(): Nest[] {
    let key: string = this.filter.toString();
    for (const nest of this.nests) {
      key += '_' + nest.id + ':' + nest.status.toString();
    }
    if (key === this.filteredCacheKey) {
      return this.filteredCache;
    }
    const result: Nest[] = [];
    for (const nest of this.nests) {
      if (this.filter === MapFilter.Online) {
        if (nest.status === NestStatus.Online) {
          result.push(nest);
        }
      } else if (this.filter === MapFilter.Charging) {
        if (nest.status === NestStatus.Charging) {
          result.push(nest);
        }
      } else if (this.filter === MapFilter.Alarm) {
        if (nest.status === NestStatus.Alarm) {
          result.push(nest);
        }
      } else if (this.filter === MapFilter.Offline) {
        if (nest.status === NestStatus.Offline) {
          result.push(nest);
        }
      } else {
        result.push(nest);
      }
    }
    this.filteredCacheKey = key;
    this.filteredCache = result;
    return result;
  }

  /** 保证底部卡片始终对应一个当前筛选下可见的机巢。 */
  private ensureSelection(): void {
    const visible: Nest[] = this.filteredNests();
    if (visible.length === 0) {
      this.selectedId = '';
      return;
    }
    for (const nest of visible) {
      if (nest.id === this.selectedId) {
        return;
      }
    }
    this.selectedId = visible[0].id;
  }

  private selectedNest(): Nest | null {
    for (const nest of this.nests) {
      if (nest.id === this.selectedId) {
        return nest;
      }
    }
    return null;
  }

  /**
   * 常用机巢列表，按用户添加顺序返回。
   *
   * @returns 常用机巢
   */
  private favoriteNests(): Nest[] {
    const result: Nest[] = [];
    for (const id of this.favoriteIds) {
      for (const nest of this.nests) {
        if (nest.id === id) {
          result.push(nest);
          break;
        }
      }
    }
    return result;
  }

  private onNestsChanged(): void {
    this.ensureSelection();
  }

  private setFilter(filter: MapFilter): void {
    if (this.filter === filter) {
      return;
    }
    this.filter = filter;
    this.ensureSelection();
    // 等筛选后的标记列表刷新完，再把相机自适应到全部可见设备
    this.camera.fitAll();
  }

  /**
   * 地图中心变化后更新距离显示；卡片顺序在全屏打开时已经固定，不随相机移动重排。
   *
   * @param latitude 纬度
   * @param longitude 经度
   */
  private onMapCenterChanged(latitude: number, longitude: number): void {
    if (Math.abs(latitude - this.centerLat) < 0.00005 &&
      Math.abs(longitude - this.centerLng) < 0.00005) {
      return;
    }
    this.centerLat = latitude;
    this.centerLng = longitude;
  }

  /**
   * 堆叠卡切换到某张卡片时同步选中标记，并把地图相机移动到该机巢。
   *
   * @param nestId 机巢 ID
   */
  private onStackSelection(nestId: string): void {
    this.selectNest(nestId);
  }

  private statusText(status: NestStatus): string {
    if (status === NestStatus.Alarm) {
      return '告警';
    }
    if (status === NestStatus.Charging) {
      return '充电中';
    }
    if (status === NestStatus.Offline) {
      return '离线';
    }
    return '在线';
  }

  /**
   * 地图标签使用短名称，避免右侧标记的标签超出地图边界。
   *
   * @param nest 机巢
   * @returns 例如「机巢-03」
   */
  private markerName(nest: Nest): string {
    const index: number = nest.name.lastIndexOf('-');
    if (index >= 0 && index < nest.name.length - 1) {
      return '机巢-' + nest.name.substring(index + 1);
    }
    return nest.name;
  }

  private zoomInMap(): void {
    if (this.usingAmap() && this.camera.ready) {
      this.camera.zoomIn();
      return;
    }
    this.onToast(this.usingAmap() ? '高德地图加载中…' : '示意地图：配置高德 Key 后可缩放');
  }

  private zoomOutMap(): void {
    if (this.usingAmap() && this.camera.ready) {
      this.camera.zoomOut();
      return;
    }
    this.onToast(this.usingAmap() ? '高德地图加载中…' : '示意地图：配置高德 Key 后可缩放');
  }

  private locateMe(): void {
    if (this.usingAmap() && this.camera.ready) {
      this.camera.locate();
      return;
    }
    this.onToast(this.usingAmap() ? '高德地图加载中…' : '未配置高德 Key，暂时无法定位');
  }

  private toggleSatellite(): void {
    if (!this.usingAmap()) {
      this.onToast('未配置高德 Key，当前为示意地图');
      return;
    }
    this.satellite = !this.satellite;
    this.onToast(this.satellite ? '已切换卫星图' : '已切换标准地图');
  }

  private handleLocateResult(result: LocateResult): void {
    if (result === LocateResult.Success) {
      return;
    }
    this.onToast(result === LocateResult.Denied ?
      '未获得定位权限，请在系统设置中允许本应用使用定位' : '定位失败，请检查系统定位服务是否开启');
  }

  /** 选中机巢：高德模式下同时把相机移到该机巢。 */
  private selectNest(nestId: string): void {
    this.selectedId = nestId;
    if (this.usingAmap() && this.camera.ready) {
      this.camera.focus(nestId);
    }
  }

  /**
   * 点击地图空白处：切换为离点击位置最近的机巢。
   *
   * @param event 点击事件
   */
  private onMapTap(event: ClickEvent): void {
    const visible: Nest[] = this.filteredNests();
    if (visible.length === 0 || this.mapWidth <= 0 || this.mapHeight <= 0) {
      return;
    }
    const xPercent: number = Math.max(0, Math.min(100, event.x / this.mapWidth * 100));
    const yPercent: number = Math.max(0, Math.min(100, event.y / this.mapHeight * 100));
    let nearest: MapMarker | null = null;
    let bestDistance: number = Number.MAX_VALUE;
    for (const marker of projectNests(visible)) {
      const dx: number = marker.leftPercent - xPercent;
      const dy: number = marker.topPercent - yPercent;
      const distance: number = dx * dx + dy * dy;
      if (distance < bestDistance) {
        bestDistance = distance;
        nearest = marker;
      }
    }
    if (nearest !== null) {
      this.selectedId = nearest.nest.id;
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

  /**
   * 地图标记：彩色水滴 + 深色名称/状态标签。
   *
   * @param marker 投影后的标记
   */
  @Builder
  markerItem(marker: MapMarker, index: number) {
    Row({ space: 6 }) {
      Column({ space: 0 }) {
        Stack({ alignContent: Alignment.Center }) {
          SymbolGlyph($r('sys.symbol.airplane_fill'))
            .fontSize(15)
            .fontColor([Color.White])
        }
        .width(30)
        .height(30)
        .borderRadius(15)
        .backgroundColor(statusStyleOf(marker.nest.status, this.scheme()).foreground)
        .shadow({ radius: 6, color: this.scheme().shadow, offsetX: 0, offsetY: 3 })

        Row()
          .width(8)
          .height(8)
          .rotate({ angle: 45 })
          .backgroundColor(statusStyleOf(marker.nest.status, this.scheme()).foreground)
          .margin({ top: -4 })
      }

      Column({ space: 2 }) {
        Text(this.markerName(marker.nest))
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.White)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: 92 })

        Row({ space: 4 }) {
          Row()
            .width(5)
            .height(5)
            .borderRadius(3)
            .backgroundColor(statusStyleOf(marker.nest.status, this.scheme()).foreground)
          Text(this.statusText(marker.nest.status))
            .fontSize(9)
            .fontColor('rgba(255, 255, 255, 0.78)')
        }
      }
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 8, right: 9, top: 5, bottom: 5 })
      .borderRadius(10)
      .backgroundColor('rgba(17, 27, 40, 0.88)')
      .border({
        width: this.selectedId === marker.nest.id ? 1.5 : 0,
        color: this.selectedId === marker.nest.id ? this.scheme().accent : Color.Transparent
      })
    }
    .position({ x: marker.leftPercent.toString() + '%', y: marker.topPercent.toString() + '%' })
    .translate({ x: -15, y: -38 })
    .opacity(this.markerOpacity(index))
    .scale({ x: this.markerScale(index), y: this.markerScale(index) })
    .onClick(() => this.selectNest(marker.nest.id))
  }

  @Builder
  filterItem(filter: MapFilter, label: string) {
    Text(label)
      .width('100%')
      .textAlign(TextAlign.Center)
      .fontSize(12)
      .fontWeight(this.filter === filter ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.filter === filter ? this.scheme().accent : this.scheme().textSecondary)
      .padding({ top: 9, bottom: 9 })
      .borderRadius(12)
      .backgroundColor(this.filter === filter ? this.scheme().accentSoft : Color.Transparent)
      .onClick(() => this.setFilter(filter))
  }

  /**
   * 左侧筛选轨道。
   *
   * @param top 距地图顶部距离
   */
  @Builder
  filterRail(top: number) {
    Column({ space: 4 }) {
      this.filterItem(MapFilter.All, '全部')
      this.filterItem(MapFilter.Online, '在线')
      this.filterItem(MapFilter.Charging, '充电')
      this.filterItem(MapFilter.Alarm, '告警')
      this.filterItem(MapFilter.Offline, '离线')
    }
    .width(56)
    .padding({ left: 6, right: 6, top: 8, bottom: 8 })
    .borderRadius(24)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 14, color: this.scheme().shadow, offsetX: 0, offsetY: 5 })
    .position({ x: 12, y: top })
  }

  @Builder
  controlButton(symbol: Resource, action: () => void, active: boolean) {
    Stack({ alignContent: Alignment.Center }) {
      SymbolGlyph(symbol)
        .fontSize(18)
        .fontColor([active ? this.scheme().accent : this.scheme().textPrimary])
    }
    .width(36)
    .height(36)
    .borderRadius(12)
    .backgroundColor(active ? this.scheme().accentSoft : Color.Transparent)
    .onClick(action)
  }

  /**
   * 右侧地图控制组。
   *
   * @param top 距地图顶部距离
   */
  @Builder
  mapControls(top: number, isFullscreen: boolean) {
    Column({ space: 4 }) {
      this.controlButton(isFullscreen ? $r('sys.symbol.arrow_down_right_and_arrow_up_left') :
        $r('sys.symbol.arrow_up_left_and_arrow_down_right'), () => this.fullscreen = !this.fullscreen, false)
      this.controlButton($r('sys.symbol.paperplane_fill'), () => this.locateMe(), false)
      this.controlButton($r('sys.symbol.layer'), () => this.toggleSatellite(), this.satellite)
      this.controlButton($r('sys.symbol.plus'), () => this.zoomInMap(), false)
      this.controlButton($r('sys.symbol.minus'), () => this.zoomOutMap(), false)
    }
    .padding(5)
    .borderRadius(18)
    .backgroundColor(this.scheme().surface)
    .border({ width: 1, color: this.scheme().border })
    .shadow({ radius: 14, color: this.scheme().shadow, offsetX: 0, offsetY: 5 })
    .position({ x: '100%', y: top })
    .translate({ x: -58 })
  }

  /**
   * 地图图层：高德真实底图或内置示意地图。
   *
   * @param radius 高德地图裁剪圆角
   */
  @Builder
  mapLayer(radius: number) {
    if (this.usingAmap()) {
      AmapMapView({
        nests: this.filteredNests(),
        selectedId: this.selectedId,
        satellite: this.satellite,
        scrollGesturesEnabled: !this.stackDragging,
        controller: this.camera,
        playToken: this.markerToken,
        onSelect: (nestId: string) => this.selectNest(nestId),
        onLocateResult: (result: LocateResult) => this.handleLocateResult(result),
        onCameraCenterChanged: (latitude: number, longitude: number) =>
        this.onMapCenterChanged(latitude, longitude)
      })
        .width('100%')
        .height('100%')
        .borderRadius(radius)
        .clip(radius > 0)
    } else {
      Stack({ alignContent: Alignment.TopStart }) {
        this.mapDecoration()

        ForEach(projectNests(this.filteredNests()), (marker: MapMarker, index: number) => {
          this.markerItem(marker, index)
        }, (marker: MapMarker) => marker.nest.id + '_' + marker.nest.status.toString() + '_' +
          marker.leftPercent.toString() + '_' + marker.topPercent.toString() + '_' + this.selectedId)
      }
      .width('100%')
      .height('100%')
      .onClick((event: ClickEvent) => this.onMapTap(event))
      .onAreaChange((oldValue: Area, newValue: Area) => {
        this.mapWidth = Number(newValue.width);
        this.mapHeight = Number(newValue.height);
      })
    }
  }

  /**
   * 常用机巢：标题 + 与上方完全一致的机巢卡列表。
   */
  @Builder
  favoriteSection() {
    Column({ space: 10 }) {
      Row({ space: 6 }) {
        SymbolGlyph($r('sys.symbol.star_fill'))
          .fontSize(15)
          .fontColor([this.scheme().accent])
        Text('常用机巢')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.scheme().textPrimary)
        Text(this.favoriteNests().length.toString() + ' 个')
          .fontSize(10)
          .fontColor(this.scheme().textTertiary)
        Blank()
        Row({ space: 3 }) {
          SymbolGlyph($r('sys.symbol.plus'))
            .fontSize(11)
            .fontColor([this.scheme().accent])
          Text('添加')
            .fontSize(11)
            .fontColor(this.scheme().accent)
        }
        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
        .borderRadius(12)
        .backgroundColor(this.scheme().accentSoft)
        .onClick(() => this.onAddFavorite())
      }
      .width('100%')

      if (this.favoriteNests().length === 0) {
        Row({ space: 8 }) {
          Stack({ alignContent: Alignment.Center }) {
            SymbolGlyph($r('sys.symbol.plus'))
              .fontSize(14)
              .fontColor([this.scheme().textTertiary])
          }
          .width(30)
          .height(30)
          .borderRadius(15)
          .backgroundColor(this.scheme().surfaceMuted)

          Text('还没有常用机巢，点击从机巢列表添加')
            .fontSize(Dimens.FONT_CAPTION)
            .fontColor(this.scheme().textTertiary)
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
        .borderRadius(12)
        .backgroundColor(this.scheme().surfaceMuted)
        .onClick(() => this.onAddFavorite())
      } else {
        Column({ space: 10 }) {
          ForEach(this.favoriteNests(), (nest: Nest) => {
            NearbyNestCard({
              nest: nest,
              playToken: this.cardToken,
              onOpen: () => this.onOpenDetail(nest.id)
            })
          }, (nest: Nest) => 'fav_' + nest.id + '_' + this.cardToken.toString())
        }
        .width('100%')
      }
    }
    .width('100%')
  }

  /**
   * 当前机巢卡 + 查看全部机巢（仅普通模式下显示在地图卡片下方）。
   */
  @Builder
  nearbySection() {
    Column({ space: 10 }) {
      if (this.selectedNest() !== null) {
        ForEach([this.selectedNest() as Nest], (nest: Nest) => {
          NearbyNestCard({
            nest: nest,
            playToken: this.cardToken,
            onOpen: () => {
              if (this.fullscreen) {
                this.fullscreen = false;
              }
              this.onOpenDetail(nest.id);
            }
          })
        }, (nest: Nest) => 'selected_' + nest.id + '_' + this.cardToken.toString())
      } else {
        Text('当前筛选暂无机巢')
          .width('100%')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textSecondary)
          .textAlign(TextAlign.Center)
          .padding({ top: 18, bottom: 18 })
          .borderRadius(18)
          .backgroundColor(this.scheme().surface)
          .border({ width: 1, color: this.scheme().border })
      }

      Row({ space: 4 }) {
        Text('查看全部机巢')
          .fontSize(Dimens.FONT_SMALL)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.scheme().accent)
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(11)
          .fontColor([this.scheme().accent])
      }
      .padding({ left: 20, right: 20, top: 10, bottom: 10 })
      .borderRadius(22)
      .backgroundColor(this.scheme().surface)
      .border({ width: 1, color: this.scheme().border })
      .shadow({ radius: 12, color: this.scheme().shadow, offsetX: 0, offsetY: 4 })
      .onClick(() => {
        if (this.fullscreen) {
          this.fullscreen = false;
        }
        this.onOpenNestList();
      })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  fullscreenMap() {
    Stack({ alignContent: Alignment.Bottom }) {
      this.mapLayer(0)

      this.filterRail(this.topInset + 12)
      this.mapControls(this.topInset + 12, true)

      // 卡片堆叠贴底独立成层：手势只落在卡片区域，不会透传给底下的地图。
      Column() {
        NestCardStack({
          nests: this.filteredNests(),
          selectedId: this.selectedId,
          centerLat: this.centerLat,
          centerLng: this.centerLng,
          onCurrentChange: (nestId: string) => this.onStackSelection(nestId),
          onOpenDetail: (nestId: string) => {
            // 详情页是页面级导航，需先退出全屏模态，否则会被蒙层盖住。
            this.fullscreen = false;
            this.onOpenDetail(nestId);
          },
          onDragStateChange: (dragging: boolean) => {
            this.stackDragging = dragging;
          }
        })
      }
      .width('100%')
      .padding({ left: 12, right: 12, bottom: this.bottomInset + 16 })
      // 卡片区域优先响应手势，并阻塞同一层里下方地图的触摸，避免卡片拖动带动地图。
      .hitTestBehavior(HitTestMode.Default)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.scheme().mapLand)
    .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT],
      [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM, SafeAreaEdge.START, SafeAreaEdge.END])
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column({ space: 12 }) {
        // 默认地图卡片：约半屏高度，点击右上角全屏按钮进入全屏地图
        Stack({ alignContent: Alignment.TopStart }) {
          this.mapLayer(Dimens.RADIUS_MEDIUM)

          this.filterRail(12)
          this.mapControls(12, false)
        }
        .width('100%')
        .height(this.cardHeight)
        .borderRadius(22)
        .border({ width: 1, color: this.scheme().border })
        .clip(true)
        .backgroundColor(this.scheme().mapLand)
        .opacity(this.revealOpacity(0))
        .translate({ x: this.revealOffsetX(0), y: this.revealOffsetY(0) })

        Column() {
          this.nearbySection()
        }
        .width('100%')
        .opacity(this.revealOpacity(1))
        .translate({ x: this.revealOffsetX(1), y: this.revealOffsetY(1) })

        Column() {
          this.favoriteSection()
        }
        .width('100%')
        .opacity(this.revealOpacity(2))
        .translate({ x: this.revealOffsetX(2), y: this.revealOffsetY(2) })
      }
      .width('100%')
    }
    .width('100%')
    .bindContentCover(this.fullscreen, this.fullscreenMap(), {
      modalTransition: ModalTransition.NONE,
      onDisappear: () => {
        this.fullscreen = false;
      }
    })
  }
}