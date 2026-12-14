import { NestSceneModel, SceneAnchor, SceneFace, SceneRole, SCENE_ANCHOR_COUNT, SceneMesh } from './SceneModel';
import { NestSceneState } from './SceneState';
import { ScenePalette } from './ScenePalette';

/** 单个活动部件的刚体变换。 */
class PartTransform {
  /** 自转角。 */
  angle: number = 0;
  /** 自转中心 X。 */
  pivotX: number = 0;
  /** 自转中心 Z。 */
  pivotZ: number = 0;
  /** 编组转角。 */
  groupAngle: number = 0;
  /** 平移量。 */
  dx: number = 0;
  dy: number = 0;
  dz: number = 0;
  /** 是否需要变换。 */
  active: boolean = false;
  cosA: number = 1;
  sinA: number = 0;
  cosG: number = 1;
  sinG: number = 0;
}

/**
 * 白模软件渲染器。
 *
 * 每帧流程：相机基向量 → 逐网格刚体变换 → 背面剔除 → 透视投影 → 按深度排序 →
 * 由远及近填充多边形。没有引入任何图形库，纯 Canvas 2D，离线可用。
 */
export class SceneRenderer {
  /** 相机视场角。 */
  private static readonly FOV: number = 34 * Math.PI / 180;
  /** 相机注视高度。 */
  private static readonly TARGET_Y: number = 1.02;
  /** 光照方向（已归一化）。 */
  private static readonly LIGHT_X: number = 0.42;
  private static readonly LIGHT_Y: number = 0.80;
  private static readonly LIGHT_Z: number = 0.43;
  /** 单个面的顶点上限（圆柱顶盖分段较多，留足余量）。 */
  private static readonly MAX_POINTS: number = 24;
  /** 每个顶点在缓冲中占用的槽位（x、y、深度）。 */
  private static readonly STRIDE: number = 3;

  /** 面深度。 */
  private depth: number[] = [];
  /** 顶点屏幕坐标与深度。 */
  private vertexBuffer: number[] = [];
  /** 面顶点数。 */
  private points: number[] = [];
  /** 面明暗档位。 */
  private levels: number[] = [];
  /** 面材质角色。 */
  private roles: number[] = [];
  /** 排序索引。 */
  private order: number[] = [];
  /** 可见面数量。 */
  private visible: number = 0;
  /** 模型面总数。 */
  private total: number = 0;

  private transforms: PartTransform[] = [];

  /** 背景渐变缓存。 */
  private gradient: CanvasGradient | null = null;
  private gradientWidth: number = 0;
  private gradientHeight: number = 0;
  private gradientPalette: ScenePalette | null = null;

  constructor() {
    for (let i: number = 0; i < SCENE_ANCHOR_COUNT; i++) {
      this.transforms.push(new PartTransform());
    }
  }

  /**
   * 绑定模型并预分配缓冲。
   *
   * @param model 白模
   */
  bind(model: NestSceneModel): void {
    this.total = model.faceCount;
    this.depth = new Array<number>(this.total);
    this.points = new Array<number>(this.total);
    this.levels = new Array<number>(this.total);
    this.roles = new Array<number>(this.total);
    this.order = new Array<number>(this.total);
    this.vertexBuffer = new Array<number>(this.total * SceneRenderer.MAX_POINTS * SceneRenderer.STRIDE);
  }

  /**
   * 渲染一帧。
   *
   * @param ctx 画布上下文
   * @param model 白模
   * @param palette 配色
   * @param state 动画状态
   * @param width 画布宽（vp）
   * @param height 画布高（vp）
   */
  render(ctx: CanvasRenderingContext2D, model: NestSceneModel, palette: ScenePalette,
    state: NestSceneState, width: number, height: number): void {
    if (width < 2 || height < 2 || this.total === 0) {
      return;
    }
    this.paintBackground(ctx, palette, width, height);
    palette.setSignalColor(state.signalHex());
    this.computeTransforms(state);

    const centerX: number = width / 2;
    const centerY: number = height / 2;
    // 宽屏（平板 / 全屏）上按长宽比放大取景，避免白模缩在画面中间
    const virtualHeight: number = Math.max(height, width / 1.45);
    const focal: number = (virtualHeight / 2) / Math.tan(SceneRenderer.FOV / 2);

    // 轨道相机：以注视点为中心的球坐标
    const cp: number = Math.cos(state.pitch);
    const sp: number = Math.sin(state.pitch);
    const camX: number = Math.sin(state.yaw) * cp * state.distance;
    const camY: number = SceneRenderer.TARGET_Y + sp * state.distance;
    const camZ: number = Math.cos(state.yaw) * cp * state.distance;

    let fx: number = -camX;
    let fy: number = SceneRenderer.TARGET_Y - camY;
    let fz: number = -camZ;
    const fLen: number = Math.sqrt(fx * fx + fy * fy + fz * fz);
    fx /= fLen;
    fy /= fLen;
    fz /= fLen;

    let rx: number = -fz;
    let rz: number = fx;
    const rLen: number = Math.sqrt(rx * rx + rz * rz);
    rx /= rLen;
    rz /= rLen;

    const ux: number = -rz * fy;
    const uy: number = rz * fx - rx * fz;
    const uz: number = rx * fy;

    this.drawGround(ctx, palette, camX, camY, camZ, fx, fy, fz, rx, rz, ux, uy, uz,
      focal, centerX, centerY);

    this.visible = 0;
    // 状态灯呼吸：只在灯珠材质上叠加档位，避免整机亮度跟着跳；离线时灯完全熄灭
    const signalBoost: number = state.offline ? 0 : Math.round(state.pulse * 5);
    for (const mesh of model.meshes) {
      const boost: number = mesh.role === SceneRole.Signal ? signalBoost : 0;
      for (const face of mesh.faces) {
        const index: number = this.visible;
        if (index >= this.total) {
          break;
        }
        if (this.projectFace(mesh, face, this.transforms[mesh.anchor], index, boost, camX, camY, camZ,
          fx, fy, fz, rx, rz, ux, uy, uz, focal, centerX, centerY)) {
          this.roles[index] = mesh.role;
          this.visible += 1;
        }
      }
    }
    this.paintFaces(ctx, palette);
  }

  /**
   * 绘制背景渐变。
   */
  private paintBackground(ctx: CanvasRenderingContext2D, palette: ScenePalette,
    width: number, height: number): void {
    if (this.gradient === null || this.gradientWidth !== width ||
      this.gradientHeight !== height || this.gradientPalette !== palette) {
      const gradient: CanvasGradient = ctx.createLinearGradient(0, 0, 0, height);
      gradient.addColorStop(0, palette.backgroundTop);
      gradient.addColorStop(1, palette.backgroundBottom);
      this.gradient = gradient;
      this.gradientWidth = width;
      this.gradientHeight = height;
      this.gradientPalette = palette;
    }
    ctx.fillStyle = this.gradient;
    ctx.fillRect(0, 0, width, height);
  }

  /**
   * 绘制展台接触阴影与地面标记环。
   */
  private drawGround(ctx: CanvasRenderingContext2D, palette: ScenePalette,
    camX: number, camY: number, camZ: number, fx: number, fy: number, fz: number,
    rx: number, rz: number, ux: number, uy: number, uz: number,
    focal: number, centerX: number, centerY: number): void {
    const relX: number = -camX;
    const relY: number = -camY;
    const relZ: number = -camZ;
    const depth: number = relX * fx + relY * fy + relZ * fz;
    if (depth < 0.2) {
      return;
    }
    const viewX: number = relX * rx + relZ * rz;
    const viewY: number = relX * ux + relY * uy + relZ * uz;
    const originX: number = centerX + viewX / depth * focal;
    const originY: number = centerY - viewY / depth * focal;

    // 用圆心与 (2.9, 0, 0) 两点的投影差估算地面半径
    const edgeRelX: number = 2.9 - camX;
    const edgeDepth: number = edgeRelX * fx + relY * fy + relZ * fz;
    if (edgeDepth < 0.2) {
      return;
    }
    const edgeViewX: number = edgeRelX * rx + relZ * rz;
    const edgeViewY: number = edgeRelX * ux + relY * uy + relZ * uz;
    const projectedX: number = centerX + edgeViewX / edgeDepth * focal;
    const radiusX: number = Math.abs(projectedX - originX) + 2;
    if (radiusX < 6) {
      return;
    }
    const radiusY: number = radiusX * 0.34;

    ctx.save();
    ctx.translate(originX, originY);
    ctx.scale(1, radiusY / radiusX);
    // 用几层递减的椭圆叠出柔和投影：比每帧创建径向渐变便宜得多
    ctx.fillStyle = palette.shadowInner;
    const layers: number = 4;
    for (let i: number = layers; i >= 1; i--) {
      ctx.globalAlpha = 0.07 * (layers - i + 1);
      ctx.beginPath();
      ctx.arc(0, 0, radiusX * i / layers, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.globalAlpha = 1;

    ctx.globalAlpha = 0.20;
    ctx.strokeStyle = palette.ringColor;
    ctx.lineWidth = 2.2;
    ctx.beginPath();
    ctx.arc(0, 0, radiusX * 0.84, 0, Math.PI * 2);
    ctx.stroke();
    ctx.globalAlpha = 1;
    ctx.restore();
  }

  /**
   * 变换、剔除并投影一个面。
   *
   * @returns 是否可见
   */
  private projectFace(mesh: SceneMesh, face: SceneFace, transform: PartTransform,
    index: number, boost: number, camX: number, camY: number, camZ: number,
    fx: number, fy: number, fz: number, rx: number, rz: number,
    ux: number, uy: number, uz: number, focal: number,
    centerX: number, centerY: number): boolean {
    const count: number = face.indices.length;
    if (count > SceneRenderer.MAX_POINTS) {
      return false;
    }
    const cosA: number = transform.cosA;
    const sinA: number = transform.sinA;
    const cosG: number = transform.cosG;
    const sinG: number = transform.sinG;
    const base: number = index * SceneRenderer.MAX_POINTS * SceneRenderer.STRIDE;

    let sumX: number = 0;
    let sumY: number = 0;
    let sumZ: number = 0;
    for (let i: number = 0; i < count; i++) {
      const vertexIndex: number = face.indices[i] * 3;
      let x: number = mesh.verts[vertexIndex];
      let y: number = mesh.verts[vertexIndex + 1];
      let z: number = mesh.verts[vertexIndex + 2];
      if (transform.active) {
        if (sinA !== 0) {
          const localX: number = x - transform.pivotX;
          const localZ: number = z - transform.pivotZ;
          x = transform.pivotX + localX * cosA + localZ * sinA;
          z = transform.pivotZ - localX * sinA + localZ * cosA;
        }
        if (sinG !== 0) {
          const rotatedX: number = x * cosG + z * sinG;
          z = -x * sinG + z * cosG;
          x = rotatedX;
        }
        x += transform.dx;
        y += transform.dy;
        z += transform.dz;
      }
      sumX += x;
      sumY += y;
      sumZ += z;
      this.vertexBuffer[base + i * 3] = x;
      this.vertexBuffer[base + i * 3 + 1] = y;
      this.vertexBuffer[base + i * 3 + 2] = z;
    }
    sumX /= count;
    sumY /= count;
    sumZ /= count;

    // 局部法线先随自转、再随编组旋转
    const spinX: number = face.nx * cosA + face.nz * sinA;
    const spinZ: number = -face.nx * sinA + face.nz * cosA;
    const nx: number = spinX * cosG + spinZ * sinG;
    const nz: number = -spinX * sinG + spinZ * cosG;
    if (nx * (camX - sumX) + face.ny * (camY - sumY) + nz * (camZ - sumZ) <= 0) {
      return false;
    }
    const level: number = SceneRenderer.shadeLevel(nx, face.ny, nz);
    this.levels[index] = Math.min(ScenePalette.LEVELS - 1, level + boost);

    let depthSum: number = 0;
    for (let i: number = 0; i < count; i++) {
      const relX: number = this.vertexBuffer[base + i * 3] - camX;
      const relY: number = this.vertexBuffer[base + i * 3 + 1] - camY;
      const relZ: number = this.vertexBuffer[base + i * 3 + 2] - camZ;
      const depth: number = relX * fx + relY * fy + relZ * fz;
      if (depth < 0.15) {
        return false;
      }
      const viewX: number = relX * rx + relZ * rz;
      const viewY: number = relX * ux + relY * uy + relZ * uz;
      this.vertexBuffer[base + i * 3] = centerX + viewX / depth * focal;
      this.vertexBuffer[base + i * 3 + 1] = centerY - viewY / depth * focal;
      depthSum += depth;
    }
    this.points[index] = count;
    this.depth[index] = depthSum / count;
    return true;
  }

  /**
   * 由远及近填充所有可见面。
   */
  private paintFaces(ctx: CanvasRenderingContext2D, palette: ScenePalette): void {
    const count: number = this.visible;
    const order: number[] = this.order;
    const depth: number[] = this.depth;
    for (let i: number = 0; i < count; i++) {
      order[i] = i;
    }
    // 只对可见面排序：不截断长度会把上一帧的残留索引一起排进来
    order.length = count;
    order.sort((a: number, b: number): number => depth[b] - depth[a]);

    ctx.lineJoin = 'round';
    // 不描边：把每个多边形沿重心外扩 0.5px，既省掉一半绘制调用，又不会露出背景缝
    for (let i: number = 0; i < count; i++) {
      const faceIndex: number = order[i];
      const pointCount: number = this.points[faceIndex];
      if (pointCount < 3) {
        continue;
      }
      const base: number = faceIndex * SceneRenderer.MAX_POINTS * SceneRenderer.STRIDE;
      let centerX: number = 0;
      let centerY: number = 0;
      for (let p: number = 0; p < pointCount; p++) {
        centerX += this.vertexBuffer[base + p * SceneRenderer.STRIDE];
        centerY += this.vertexBuffer[base + p * SceneRenderer.STRIDE + 1];
      }
      centerX /= pointCount;
      centerY /= pointCount;
      ctx.beginPath();
      for (let p: number = 0; p < pointCount; p++) {
        const x: number = this.vertexBuffer[base + p * SceneRenderer.STRIDE];
        const y: number = this.vertexBuffer[base + p * SceneRenderer.STRIDE + 1];
        const dx: number = x - centerX;
        const dy: number = y - centerY;
        const length: number = Math.sqrt(dx * dx + dy * dy);
        const scale: number = length < 0.001 ? 0 : 0.5 / length;
        if (p === 0) {
          ctx.moveTo(x + dx * scale, y + dy * scale);
        } else {
          ctx.lineTo(x + dx * scale, y + dy * scale);
        }
      }
      ctx.closePath();
      ctx.fillStyle = palette.colorOf(this.roles[faceIndex], this.levels[faceIndex]);
      ctx.fill();
    }
  }

  /**
   * 计算各锚点的刚体变换。
   *
   * @param state 动画状态
   */
  private computeTransforms(state: NestSceneState): void {
    for (const transform of this.transforms) {
      transform.active = false;
      transform.angle = 0;
      transform.groupAngle = 0;
      transform.dx = 0;
      transform.dy = 0;
      transform.dz = 0;
      transform.pivotX = 0;
      transform.pivotZ = 0;
    }
    const platformY: number = NestSceneState.PLATFORM_LOW +
      (NestSceneState.PLATFORM_HIGH - NestSceneState.PLATFORM_LOW) * state.platform;
    const liftHeight: number = Math.sin(state.hatch * Math.PI) * 0.022;
    const bob: number = state.spin > 0.3 ?
      Math.sin(state.elapsed * 2.2) * 0.018 * state.spin : 0;
    const droneY: number = platformY + NestSceneState.DRONE_LIFT + state.altitude + bob;

    const left: PartTransform = this.transforms[SceneAnchor.HatchLeft];
    left.active = true;
    left.dx = -NestSceneState.HATCH_SHIFT * state.hatch;
    left.dy = liftHeight;

    const right: PartTransform = this.transforms[SceneAnchor.HatchRight];
    right.active = true;
    right.dx = NestSceneState.HATCH_SHIFT * state.hatch;
    right.dy = liftHeight;

    const platform: PartTransform = this.transforms[SceneAnchor.Platform];
    platform.active = true;
    platform.dy = platformY - NestSceneState.PLATFORM_LOW;

    const drone: PartTransform = this.transforms[SceneAnchor.Drone];
    drone.active = true;
    drone.dy = droneY;
    drone.groupAngle = state.droneYaw;

    for (let i: number = 0; i < 4; i++) {
      const rotor: PartTransform = this.transforms[SceneAnchor.Rotor0 + i];
      rotor.active = true;
      rotor.angle = state.rotorAngle;
      rotor.dy = droneY;
      rotor.groupAngle = state.droneYaw;
    }
    for (const transform of this.transforms) {
      transform.cosA = Math.cos(transform.angle);
      transform.sinA = Math.sin(transform.angle);
      transform.cosG = Math.cos(transform.groupAngle);
      transform.sinG = Math.sin(transform.groupAngle);
      if (transform.sinA === 0 && transform.sinG === 0 &&
        transform.dx === 0 && transform.dy === 0 && transform.dz === 0) {
        transform.active = false;
      }
    }
  }

  /**
   * 朗伯光照取档。
   */
  private static shadeLevel(nx: number, ny: number, nz: number): number {
    const lambert: number = nx * SceneRenderer.LIGHT_X + ny * SceneRenderer.LIGHT_Y +
      nz * SceneRenderer.LIGHT_Z;
    const lit: number = 0.26 + 0.74 * Math.max(0, lambert);
    const level: number = Math.round(lit * (ScenePalette.LEVELS - 1));
    return Math.max(0, Math.min(ScenePalette.LEVELS - 1, level));
  }
}