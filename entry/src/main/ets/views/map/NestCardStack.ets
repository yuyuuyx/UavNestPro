import { curves } from '@kit.ArkUI';
import { Nest } from '../../model/Nest';
import { Dimens } from '../../theme/Dimens';
import { ColorScheme, schemeOf, ThemeMode, themeModeOf } from '../../theme/AppTheme';
import { NearbyNestCard } from '../../components/NearbyNestCard';

/** 相邻卡片露出的纵向距离（vp）。 */
const CARD_GAP: number = 14;
/** 拖拽换算行程（vp），用于后方卡片连续缩放/位移。 */
const DRAG_RANGE: number = 220;
/** 松手切换的距离阈值（vp）。 */
const SWITCH_DISTANCE: number = 60;
/** 松手切换的速度阈值（vp/s）。 */
const SWITCH_VELOCITY: number = 600;
/** 上一张卡片从顶部进入时的隐藏行程（vp）。 */
const HIDDEN_TRAVEL: number = 280;
/** 后方最多露出的卡片层数（不含当前卡）。 */
const VISIBLE_DEPTH: number = 2;
/** 堆叠区底部为露出层预留的空间（vp）。 */
const STACK_FOOTER: number = CARD_GAP * VISIBLE_DEPTH + 4;

/**
 * 地图全屏底部的机巢卡片堆叠。
 *
 * 当前卡完整显示，后续卡片向下逐层错开露出底边；首尾相接循环滑动，
 * 上滑切到下一张、下滑切到上一张。拖动过程直接更新 offset/scale/opacity，
 * 松手后用 springMotion 完成切换或回弹。
 */
@Component
export struct NestCardStack {
  @StorageProp('themeMode') themeMode: string = ThemeMode.Light;
  /** 机巢列表（组件内部在列表变化时按距地图中心排序并保持顺序稳定）。 */
  @Prop @Watch('onNestsChanged') nests: Nest[] = [];
  /** 地图当前选中的机巢 ID，用于从地图点选同步到卡片。 */
  @Prop @Watch('onSelectedChanged') selectedId: string = '';
  /** 排序参考点：地图中心。 */
  @Prop centerLat: number = 0;
  @Prop centerLng: number = 0;
  /** 当前卡片变化时回传机巢 ID。 */
  onCurrentChange: (nestId: string) => void = () => {
  };
  /** 点击卡片：当前卡打开详情，后方卡片切换为当前卡。 */
  onOpenDetail: (nestId: string) => void = () => {
  };
  /** 卡片拖动状态变化，页面用于暂时关闭地图平移手势。 */
  onDragStateChange: (dragging: boolean) => void = () => {
  };

  @State private currentIndex: number = 0;
  @State private dragOffset: number = 0;
  /**
   * 固定顺序的卡片列表：筛选结果变化时重排一次，实时读数刷新时保持顺序不变。
   */
  @State private ordered: Nest[] = [];

  private animating: boolean = false;
  private dragging: boolean = false;
  private suppressClick: boolean = false;
  private lastKnownId: string = '';
  private animationTimer: number = -1;
  /** 上一次排序使用的机巢集合签名，用于区分「数据刷新」与「筛选结果变化」。 */
  private orderSignature: string = '';

  aboutToAppear(): void {
    this.refreshOrder();
    const list: Nest[] = this.ordered;
    if (list.length === 0) {
      return;
    }
    let index: number = list.findIndex((nest: Nest): boolean => nest.id === this.selectedId);
    if (index < 0) {
      index = 0;
    }
    this.currentIndex = index;
    this.lastKnownId = list[index].id;
  }

  aboutToDisappear(): void {
    this.clearAnimationTimer();
    this.onDragStateChange(false);
  }

  private scheme(): ColorScheme {
    return schemeOf(themeModeOf(this.themeMode));
  }

  private clamp(value: number, min: number, max: number): number {
    return Math.min(max, Math.max(min, value));
  }

  private modulo(value: number, total: number): number {
    if (total <= 0) {
      return 0;
    }
    return ((value % total) + total) % total;
  }

  private distanceKm(lat1: number, lng1: number, lat2: number, lng2: number): number {
    const rad: number = Math.PI / 180;
    const dLat: number = (lat2 - lat1) * rad;
    const dLng: number = (lng2 - lng1) * rad;
    const a: number = Math.sin(dLat / 2) * Math.sin(dLat / 2) +
      Math.cos(lat1 * rad) * Math.cos(lat2 * rad) * Math.sin(dLng / 2) * Math.sin(dLng / 2);
    return 6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  }

  private sortCenterLat(): number {
    if (this.centerLat !== 0) {
      return this.centerLat;
    }
    return this.nests.length > 0 ? this.nests[0].latitude : 0;
  }

  private sortCenterLng(): number {
    if (this.centerLng !== 0) {
      return this.centerLng;
    }
    return this.nests.length > 0 ? this.nests[0].longitude : 0;
  }

  private sortedNests(): Nest[] {
    return this.ordered;
  }

  /**
   * 机巢集合签名：只关心筛选后有哪些机巢，不关心顺序和实时读数。
   */
  private signatureOf(): string {
    const ids: string[] = [];
    for (const nest of this.nests) {
      ids.push(nest.id);
    }
    ids.sort();
    return ids.join(',');
  }

  /**
   * 按当前地图中心从近到远生成一次固定顺序。
   *
   * 之后相机移动到某张卡片对应的机巢时不再重排，保证循环滑动覆盖全部机巢。
   */
  private refreshOrder(): void {
    const list: Nest[] = this.nests.slice();
    const lat: number = this.sortCenterLat();
    const lng: number = this.sortCenterLng();
    list.sort((a: Nest, b: Nest): number => {
      const da: number = this.distanceKm(lat, lng, a.latitude, a.longitude);
      const db: number = this.distanceKm(lat, lng, b.latitude, b.longitude);
      return da - db;
    });
    this.ordered = list;
    this.orderSignature = this.signatureOf();
  }

  private distanceLabel(nest: Nest): string {
    const meters: number = this.distanceKm(this.sortCenterLat(), this.sortCenterLng(),
      nest.latitude, nest.longitude) * 1000;
    if (meters < 1000) {
      return Math.round(meters).toString() + ' m';
    }
    return (meters / 1000).toFixed(1) + ' km';
  }

  private onNestsChanged(): void {
    if (this.signatureOf() === this.orderSignature) {
      // 同一批机巢的实时数据刷新：保持既有顺序，只替换为最新对象，
      // 避免相机跟随切卡移动时把卡片顺序重排。
      const refreshed: Nest[] = [];
      for (const old of this.ordered) {
        for (const nest of this.nests) {
          if (nest.id === old.id) {
            refreshed.push(nest);
            break;
          }
        }
      }
      this.ordered = refreshed;
      return;
    }
    this.refreshOrder();
    const list: Nest[] = this.ordered;
    if (list.length === 0) {
      this.currentIndex = 0;
      this.dragOffset = 0;
      this.lastKnownId = '';
      return;
    }
    let index: number = list.findIndex((nest: Nest): boolean => nest.id === this.lastKnownId);
    if (index < 0) {
      index = list.findIndex((nest: Nest): boolean => nest.id === this.selectedId);
    }
    if (index < 0) {
      index = this.clamp(this.currentIndex, 0, list.length - 1);
    }
    this.currentIndex = index;
    this.lastKnownId = list[index].id;
    this.dragOffset = 0;
  }

  private onSelectedChanged(): void {
    const list: Nest[] = this.sortedNests();
    const index: number = list.findIndex((nest: Nest): boolean => nest.id === this.selectedId);
    if (index >= 0 && index !== this.currentIndex) {
      this.clearAnimationTimer();
      this.animating = false;
      this.currentIndex = index;
      this.lastKnownId = this.selectedId;
      this.dragOffset = 0;
    }
  }

  private upProgress(): number {
    return this.clamp(-this.dragOffset / DRAG_RANGE, 0, 1);
  }

  private downProgress(): number {
    return this.clamp(this.dragOffset / DRAG_RANGE, 0, 1);
  }

  /**
   * 计算卡片相对当前卡的层数。
   *
   * 向后循环取层数，因此最后一张的下一张就是第一张；
   * 下拉时把上一张映射到 -1，从顶部带入。
   *
   * @param index 卡片在固定顺序中的下标
   * @returns 0 为当前卡，正数为后方卡片，-1 为从顶部进入的上一张
   */
  private depthOf(index: number): number {
    const total: number = this.sortedNests().length;
    if (total === 0) {
      return 0;
    }
    const forward: number = this.modulo(index - this.currentIndex, total);
    if (forward === 0) {
      return 0;
    }
    if (this.dragOffset > 0 && forward === total - 1) {
      return -1;
    }
    return forward;
  }

  private cardTranslateY(index: number): number {
    const depth: number = this.depthOf(index);
    if (depth === 0) {
      return this.dragOffset;
    }
    if (depth === -1) {
      return -HIDDEN_TRAVEL * (1 - this.downProgress());
    }
    const base: number = CARD_GAP * depth;
    if (this.dragOffset > 0) {
      return base + this.dragOffset * 0.05 * depth;
    }
    return base * (1 - this.upProgress());
  }

  private cardScale(index: number): number {
    const depth: number = this.depthOf(index);
    if (depth === 0) {
      return 1 - 0.03 * this.upProgress();
    }
    if (depth === -1) {
      return 0.96 + 0.04 * this.downProgress();
    }
    const base: number = Math.max(0.9, 1 - 0.04 * depth);
    return base + (1 - base) * this.upProgress();
  }

  private cardOpacity(index: number): number {
    const depth: number = this.depthOf(index);
    if (depth === 0) {
      return 1 - 0.3 * this.upProgress();
    }
    if (depth === -1) {
      return this.downProgress();
    }
    const base: number = 1 - 0.07 * depth;
    if (this.dragOffset > 0) {
      return base * (1 - 0.25 * this.downProgress());
    }
    return base + (1 - base) * this.upProgress();
  }

  private cardZ(index: number): number {
    const depth: number = this.depthOf(index);
    if (depth === 0) {
      return 100;
    }
    if (depth === -1) {
      return 110;
    }
    return 90 - depth;
  }

  private isShowing(index: number): boolean {
    const depth: number = this.depthOf(index);
    if (depth < 0) {
      return true;
    }
    return depth <= VISIBLE_DEPTH;
  }

  private clearAnimationTimer(): void {
    if (this.animationTimer >= 0) {
      clearTimeout(this.animationTimer);
      this.animationTimer = -1;
    }
  }

  /**
   * 循环切换当前卡：用 springMotion 将拖拽进度平滑过渡到新索引。
   *
   * @param rawTarget 目标索引，超出范围时自动首尾相接
   */
  private switchTo(rawTarget: number): void {
    const list: Nest[] = this.sortedNests();
    const total: number = list.length;
    if (this.animating || total <= 1) {
      return;
    }
    const target: number = this.modulo(rawTarget, total);
    if (target === this.currentIndex) {
      return;
    }
    this.animating = true;
    this.clearAnimationTimer();
    const targetId: string = list[target].id;
    this.getUIContext().animateTo({
      duration: 360,
      curve: curves.springMotion(0.45, 0.82)
    }, () => {
      this.currentIndex = target;
      this.dragOffset = 0;
    });
    this.lastKnownId = targetId;
    this.onCurrentChange(targetId);
    this.animationTimer = setTimeout(() => {
      this.animating = false;
      this.dragOffset = 0;
      this.animationTimer = -1;
    }, 380);
  }

  /**
   * 未达到阈值时弹性回到原位。
   */
  private springBack(): void {
    this.animating = true;
    this.clearAnimationTimer();
    this.getUIContext().animateTo({
      duration: 320,
      curve: curves.springMotion(0.4, 0.86)
    }, () => {
      this.dragOffset = 0;
    });
    this.animationTimer = setTimeout(() => {
      this.animating = false;
      this.dragOffset = 0;
      this.animationTimer = -1;
    }, 340);
  }

  private handlePanStart(): void {
    if (this.animating || this.sortedNests().length <= 1) {
      return;
    }
    this.dragging = true;
    this.suppressClick = false;
    this.onDragStateChange(true);
  }

  private handlePanUpdate(event: GestureEvent): void {
    if (this.animating) {
      return;
    }
    if (this.sortedNests().length <= 1) {
      this.dragOffset = 0;
      return;
    }
    if (Math.abs(event.offsetY) > 4) {
      this.suppressClick = true;
    }
    this.dragOffset = event.offsetY;
  }

  private handlePanEnd(event: GestureEvent): void {
    this.dragging = false;
    this.onDragStateChange(false);
    if (this.animating) {
      return;
    }
    this.decideEnd(event.velocityY);
  }

  private handlePanCancel(): void {
    this.dragging = false;
    this.onDragStateChange(false);
    if (!this.animating) {
      this.springBack();
    }
  }

  private decideEnd(velocityY: number = 0): void {
    if (this.sortedNests().length <= 1) {
      this.springBack();
      return;
    }
    const fastUp: boolean = velocityY < -SWITCH_VELOCITY;
    const fastDown: boolean = velocityY > SWITCH_VELOCITY;
    if (this.dragOffset < -SWITCH_DISTANCE || fastUp) {
      this.switchTo(this.currentIndex + 1);
    } else if (this.dragOffset > SWITCH_DISTANCE || fastDown) {
      this.switchTo(this.currentIndex - 1);
    } else {
      this.springBack();
    }
  }

  private handleCardClick(index: number): void {
    if (this.animating || this.dragging || this.suppressClick || Math.abs(this.dragOffset) > 4) {
      return;
    }
    const list: Nest[] = this.sortedNests();
    if (index < 0 || index >= list.length) {
      return;
    }
    if (index === this.currentIndex) {
      this.onOpenDetail(list[index].id);
    } else {
      this.switchTo(index);
    }
  }

  build() {
    Column() {
      if (this.sortedNests().length === 0) {
        Text('当前筛选暂无机巢')
          .width('100%')
          .fontSize(Dimens.FONT_SMALL)
          .fontColor(this.scheme().textSecondary)
          .textAlign(TextAlign.Center)
          .padding({ top: 18, bottom: 18 })
          .borderRadius(18)
          .backgroundColor(this.scheme().surface)
          .border({ width: 1, color: this.scheme().border })
      } else {
        Stack({ alignContent: Alignment.Top }) {
          ForEach(this.sortedNests(), (nest: Nest, index: number) => {
            if (this.isShowing(index)) {
              NearbyNestCard({
                nest: nest,
                distanceText: this.distanceLabel(nest),
                onOpen: () => this.handleCardClick(index)
              })
                .width('100%')
                .translate({ y: this.cardTranslateY(index) })
                .scale({ x: this.cardScale(index), y: this.cardScale(index) })
                .opacity(this.cardOpacity(index))
                .zIndex(this.cardZ(index))
            }
          }, (nest: Nest) => 'nest_stack_' + nest.id)
        }
        .width('100%')
        .padding({ bottom: STACK_FOOTER })
        .clip(false)
      }
    }
    .width('100%')
    // Default：自身与卡片子节点响应触摸，同时阻塞其下方地图的触摸测试，
    // 避免拖动卡片时地图一起平移。
    .hitTestBehavior(HitTestMode.Default)
    .onTouch((event: TouchEvent) => {
      // 新手势按下时恢复点击，避免上一次拖动后点击被永久抑制。
      if (event.type === TouchType.Down) {
        this.suppressClick = false;
      }
    })
    .parallelGesture(
      PanGesture({ direction: PanDirection.Vertical, distance: 4 })
        .onActionStart(() => this.handlePanStart())
        .onActionUpdate((event: GestureEvent) => this.handlePanUpdate(event))
        .onActionEnd((event: GestureEvent) => this.handlePanEnd(event))
        .onActionCancel(() => this.handlePanCancel())
    )
  }
}