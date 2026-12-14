import {
  AMap,
  BitmapDescriptor,
  CameraUpdate,
  CameraUpdateFactory,
  CoordinateConverter,
  CoordType,
  LatLng,
  LatLngBounds,
  LatLngBoundsBuilder,
  MapType,
  MapView,
  MapViewComponent,
  MapViewCreateCallback,
  MapViewManager,
  Marker,
  MarkerOptions,
  MyLocationStyle,
  OnCameraChangeListener,
  CameraPosition,
  UiSettings
} from '@amap/amap_lbs_map3d';
import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { geoLocationManager } from '@kit.LocationKit';
import { AmapConfig } from '../../common/AmapConfig';
import { Logger } from '../../common/Logger';
import { Nest, NestStatus } from '../../model/Nest';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { LocateResult, MapCameraController } from '../../viewmodel/MapCameraController';
import { AmapMarkerIcons } from './AmapMarkerIcons';

/**
 * 高德地图容器。
 *
 * 负责 MapViewComponent 的生命周期、AMap 实例获取、机巢标记同步与相机操作，
 * 页面只关心「点选了哪个机巢」与「点了哪个相机按钮」，不直接接触原生地图对象。
 *
 * 生命周期约定：MapViewComponent 创建时会触发 MapViewManager 的全局回调，
 * 因此必须在 aboutToAppear 注册、aboutToDisappear 反注册并销毁 MapView。
 */
@Component
export struct AmapMapView {
  /** 机巢列表，变化时重建地图标记。 */
  @Prop @Watch('onNestsChanged') nests: Nest[] = [];

  /** 当前选中的机巢；变化时放大对应标记。 */
  @Prop @Watch('onSelectedChanged') selectedId: string = '';

  /** 跟随应用深浅色，切换地图底图样式。 */
  @StorageProp('themeMode') @Watch('onThemeChanged') themeMode: string = ThemeMode.Light;

  /** 卫星图开关；开启时使用卫星底图，不再叠加夜景样式。 */
  @Prop @Watch('onSatelliteChanged') satellite: boolean = false;

  /** 是否允许地图平移手势；全屏底部堆叠卡拖动时关闭，避免与卡片手势冲突。 */
  @Prop @Watch('onScrollGesturesChanged') scrollGesturesEnabled: boolean = true;

  /** 地图卡入场完成令牌，驱动标记逐个出现。 */
  @Prop @Watch('onPlayTokenChanged') playToken: number = 0;

  /** 相机操作句柄，由本组件填充。 */
  controller: MapCameraController = new MapCameraController();

  /** 标记或空白处被点击时回传机巢 ID，空串表示取消选中。 */
  onSelect: (nestId: string) => void = () => {
  };

  /** 定位结果回调，由页面负责提示文案。 */
  onLocateResult: (result: LocateResult) => void = () => {
  };

  /** 相机中心变化（停止移动后）回调，用于更新底部卡片的距离显示。 */
  onCameraCenterChanged: (latitude: number, longitude: number) => void = () => {
  };

  private mapView: MapView | undefined = undefined;
  private aMap: AMap | undefined = undefined;
  private createdCallback: MapViewCreateCallback = () => {
  };
  /** 筛选条件变化后，等新一批标记渲染完再自适应相机。 */
  private pendingFit: boolean = false;
  private markerTimers: number[] = [];

  aboutToAppear(): void {
    Logger.info('Registering AMap map view callback.');
    this.createdCallback = (mapView?: MapView): void => {
      this.attach(mapView);
    };
    MapViewManager.getInstance().registerMapViewCreatedCallback(this.createdCallback);
  }

  aboutToDisappear(): void {
    Logger.info('Disposing AMap map view.');
    this.clearMarkerTimers();
    MapViewManager.getInstance().unregisterMapViewCreatedCallback(this.createdCallback);
    this.controller.reset();
    const mapView: MapView | undefined = this.mapView;
    this.mapView = undefined;
    this.aMap = undefined;
    if (mapView !== undefined) {
      mapView.onDestroy();
    }
  }

  /**
   * 接管新创建的 MapView。
   *
   * @param mapView SDK 创建的地图视图
   */
  private attach(mapView?: MapView): void {
    if (mapView === undefined || this.mapView !== undefined) {
      return;
    }
    this.mapView = mapView;
    mapView.onCreate();
    mapView.getMapAsync((map: AMap): void => {
      this.onMapReady(map);
    });
  }

  /**
   * 地图实例就绪后的初始化：控件、底图样式、事件与首屏相机。
   *
   * @param map 高德地图实例
   */
  private onMapReady(map: AMap): void {
    if (this.mapView === undefined) {
      return;
    }
    this.aMap = map;
    this.applyUiSettings(map);
    this.applyMapType(map);
    map.setOnCameraChangeListener(new OnCameraChangeListener(
      (position: CameraPosition): void => {
      },
      (position: CameraPosition): void => {
        this.onCameraCenterChanged(position.target.latitude, position.target.longitude);
      }
    ));
    map.setOnMarkerClickListener((marker: Marker): boolean => {
      this.onSelect(marker.getSnippet());
      return true;
    });
    map.setOnMapClickListener((point: LatLng): void => {
      // 点击地图空白处时切换到离点击点最近的机巢，便于下方卡片联动
      let nearestId: string = '';
      let bestDistance: number = Number.MAX_VALUE;
      for (const nest of this.nests) {
        const dx: number = nest.longitude - point.longitude;
        const dy: number = nest.latitude - point.latitude;
        const distance: number = dx * dx + dy * dy;
        if (distance < bestDistance) {
          bestDistance = distance;
          nearestId = nest.id;
        }
      }
      this.onSelect(nearestId);
    });
    this.renderMarkers(this.playToken > 0);
    this.recenter();
    this.controller.zoomIn = (): void => this.animate(CameraUpdateFactory.zoomIn());
    this.controller.zoomOut = (): void => this.animate(CameraUpdateFactory.zoomOut());
    this.controller.recenter = (): void => this.recenter();
    this.controller.fitAll = (): void => {
      this.pendingFit = true;
    };
    this.controller.focus = (nestId: string): void => this.focusNest(nestId);
    this.controller.locate = (): void => this.locateUser();
    this.controller.ready = true;
    Logger.info('AMap map is ready.');
  }

  /**
   * 关闭 SDK 自带控件，交互沿用应用自己的悬浮按钮。
   *
   * @param map 高德地图实例
   */
  private applyUiSettings(map: AMap): void {
    const settings: UiSettings | undefined = map.getUiSettings();
    if (settings === undefined) {
      return;
    }
    settings.setZoomControlsEnabled(false);
    settings.setScaleControlsEnabled(false);
    settings.setCompassEnabled(false);
    settings.setMyLocationButtonEnabled(false);
    settings.setRotateGesturesEnabled(false);
    settings.setTiltGesturesEnabled(false);
    settings.setScrollGesturesEnabled(this.scrollGesturesEnabled);
    settings.setAllGesturesEnabled(this.scrollGesturesEnabled);
  }

  /**
   * 切换底图：卫星图优先，其次按深浅色切换夜景 / 标准底图。
   *
   * @param map 高德地图实例
   */
  private applyMapType(map: AMap): void {
    if (this.satellite) {
      map.setMapType(MapType.MAP_TYPE_SATELLITE);
      return;
    }
    const dark: boolean = themeModeOf(this.themeMode) === ThemeMode.Dark;
    map.setMapType(dark ? MapType.MAP_TYPE_NIGHT : MapType.MAP_TYPE_NORMAL);
  }

  /**
   * 按当前机巢列表重建标记。
   *
   * 标记标题为机巢名称，snippet 复用为机巢 ID，点击时直接回传页面，
   * 并关闭 SDK 默认信息窗，改用页面自己的选中弹卡。
   */
  private renderMarkers(animate: boolean = false): void {
    const map: AMap | undefined = this.aMap;
    if (map === undefined) {
      return;
    }
    this.clearMarkerTimers();
    map.clear();
    const scheme: ColorScheme = schemeOf(themeModeOf(this.themeMode));
    const iconSizePx: number = this.getUIContext().vp2px(AmapConfig.MARKER_SIZE_VP);
    if (!animate) {
      for (const nest of this.nests) {
        this.addMarker(map, nest, scheme, iconSizePx);
      }
      return;
    }
    this.nests.forEach((nest: Nest, index: number) => {
      const timer: number = setTimeout(() => {
        this.addMarker(map, nest, scheme, iconSizePx);
      }, 80 + index * 100);
      this.markerTimers.push(timer);
    });
  }

  /** 添加单个机巢标记。 */
  private addMarker(map: AMap, nest: Nest, scheme: ColorScheme, iconSizePx: number): void {
    const selected: boolean = nest.id === this.selectedId;
    const options: MarkerOptions = new MarkerOptions();
    options.setPosition(new LatLng(nest.latitude, nest.longitude));
    options.setTitle(nest.name);
    options.setSnippet(nest.id);
    options.setAnchor(0.5, 0.5);
    options.setInfoWindowEnable(false);
    options.setZIndex(selected ? 4 : (nest.status === NestStatus.Alarm ? 3 : 2));
    const icon: BitmapDescriptor | undefined = AmapMarkerIcons.of(nest.status, scheme,
      selected ? iconSizePx * 1.35 : iconSizePx);
    if (icon !== undefined) {
      options.setIcon(icon);
    }
    map.addMarker(options);
  }

  private clearMarkerTimers(): void {
    for (const timer of this.markerTimers) {
      clearTimeout(timer);
    }
    this.markerTimers = [];
  }

  private onPlayTokenChanged(): void {
    if (this.playToken > 0) {
      this.renderMarkers(true);
    }
  }

  /**
   * 相机移动到能容纳全部机巢的范围。
   */
  private recenter(): void {
    const map: AMap | undefined = this.aMap;
    if (map === undefined) {
      return;
    }
    if (this.nests.length === 0) {
      map.moveCamera(CameraUpdateFactory.newLatLngZoom(
        new LatLng(AmapConfig.DEFAULT_LATITUDE, AmapConfig.DEFAULT_LONGITUDE), AmapConfig.DEFAULT_ZOOM));
      return;
    }
    if (this.nests.length === 1) {
      const only: Nest = this.nests[0];
      map.moveCamera(CameraUpdateFactory.newLatLngZoom(new LatLng(only.latitude, only.longitude),
        AmapConfig.FOCUS_ZOOM));
      return;
    }
    const builder: LatLngBoundsBuilder = LatLngBounds.builder();
    for (const nest of this.nests) {
      builder.include(new LatLng(nest.latitude, nest.longitude));
    }
    const bounds: LatLngBounds | undefined = builder.build();
    if (bounds === undefined) {
      return;
    }
    map.moveCamera(CameraUpdateFactory.newLatLngBounds(bounds,
      this.getUIContext().vp2px(AmapConfig.BOUNDS_PADDING_VP)));
  }

  /**
   * 相机移动到指定机巢。
   *
   * @param nestId 机巢 ID
   */
  private focusNest(nestId: string): void {
    const map: AMap | undefined = this.aMap;
    if (map === undefined) {
      return;
    }
    for (const nest of this.nests) {
      if (nest.id === nestId) {
        map.moveCamera(CameraUpdateFactory.newLatLngZoom(new LatLng(nest.latitude, nest.longitude),
          AmapConfig.FOCUS_ZOOM));
        return;
      }
    }
  }

  /**
   * 定位到设备当前位置。
   *
   * 系统定位返回 WGS-84 坐标，高德底图使用 GCJ-02，因此先做坐标转换再移动相机，
   * 同时打开高德定位图层，在地图上显示当前位置蓝点。
   */
  private locateUser(): void {
    this.doLocate().catch((error: Object) => {
      Logger.error('Failed to locate the user', error);
      this.onLocateResult(LocateResult.Failed);
    });
  }

  /**
   * 申请定位权限并读取一次当前位置。
   */
  private async doLocate(): Promise<void> {
    const map: AMap | undefined = this.aMap;
    if (map === undefined) {
      return;
    }
    const granted: boolean = await this.requestLocationPermission();
    if (!granted) {
      this.onLocateResult(LocateResult.Denied);
      return;
    }
    try {
      const request: geoLocationManager.CurrentLocationRequest = {
        priority: geoLocationManager.LocationRequestPriority.FIRST_FIX,
        scenario: geoLocationManager.LocationRequestScenario.UNSET,
        maxAccuracy: 100,
        timeoutMs: 10000
      };
      const location: geoLocationManager.Location = await geoLocationManager.getCurrentLocation(request);
      this.enableMyLocation(map);
      const target: LatLng = this.toAmapLatLng(location.latitude, location.longitude);
      map.animateCamera(CameraUpdateFactory.newLatLngZoom(target, AmapConfig.LOCATE_ZOOM));
      this.onLocateResult(LocateResult.Success);
    } catch (error) {
      Logger.error('Failed to get the current location', error);
      this.onLocateResult(LocateResult.Failed);
    }
  }

  /**
   * 申请定位权限；已授权时系统会直接返回结果，不会重复弹窗。
   *
   * @returns 是否至少授予了一项定位权限
   */
  private async requestLocationPermission(): Promise<boolean> {
    try {
      const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const manager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
      const permissions: Permissions[] = ['ohos.permission.APPROXIMATELY_LOCATION', 'ohos.permission.LOCATION'];
      const result = await manager.requestPermissionsFromUser(context, permissions);
      for (const status of result.authResults) {
        if (status === 0) {
          return true;
        }
      }
      return false;
    } catch (error) {
      Logger.error('Failed to request the location permission', error);
      return false;
    }
  }

  /**
   * 把系统定位的 WGS-84 坐标转换为高德使用的 GCJ-02 坐标。
   *
   * @param latitude 纬度
   * @param longitude 经度
   * @returns 高德坐标；转换失败时回退为原始坐标
   */
  private toAmapLatLng(latitude: number, longitude: number): LatLng {
    try {
      const context: Context = getContext(this);
      const converter: CoordinateConverter = new CoordinateConverter(context)
        .from(CoordType.GPS)
        .coord(new LatLng(latitude, longitude));
      const converted: LatLng | undefined = converter.convert();
      if (converted !== undefined) {
        return converted;
      }
    } catch (error) {
      Logger.error('Failed to convert the location coordinate', error);
    }
    return new LatLng(latitude, longitude);
  }

  /**
   * 打开高德定位图层（当前位置蓝点）。
   *
   * @param map 高德地图实例
   */
  private enableMyLocation(map: AMap): void {
    try {
      const style: MyLocationStyle = new MyLocationStyle();
      style.myLocationType(MyLocationStyle.LOCATION_TYPE_SHOW);
      map.setMyLocationStyle(style);
      map.setMyLocationEnabled(true);
    } catch (error) {
      Logger.error('Failed to show the my-location layer', error);
    }
  }

  /**
   * 执行一次带动画的相机变换。
   *
   * @param update 相机变换
   */
  private animate(update: CameraUpdate): void {
    const map: AMap | undefined = this.aMap;
    if (map === undefined) {
      return;
    }
    map.animateCamera(update);
  }

  onNestsChanged(): void {
    this.renderMarkers();
    if (this.pendingFit) {
      this.pendingFit = false;
      if (this.nests.length > 0) {
        this.recenter();
      }
    }
  }

  onSelectedChanged(): void {
    this.renderMarkers();
  }

  onThemeChanged(): void {
    const map: AMap | undefined = this.aMap;
    if (map === undefined) {
      return;
    }
    this.applyMapType(map);
    this.renderMarkers();
  }

  onSatelliteChanged(): void {
    const map: AMap | undefined = this.aMap;
    if (map === undefined) {
      return;
    }
    this.applyMapType(map);
  }

  onScrollGesturesChanged(): void {
    const map: AMap | undefined = this.aMap;
    if (map === undefined) {
      return;
    }
    const settings: UiSettings | undefined = map.getUiSettings();
    if (settings !== undefined) {
      settings.setScrollGesturesEnabled(this.scrollGesturesEnabled);
      settings.setAllGesturesEnabled(this.scrollGesturesEnabled);
    }
  }

  build() {
    MapViewComponent()
      .width('100%')
      .height('100%')
  }
}