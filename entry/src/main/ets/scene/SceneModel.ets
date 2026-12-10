/**
 * 无人机机场三维白模几何。
 *
 * 参考产品演示中的「白模」：整机由长方体与圆柱拼装，舱盖可滑移、升降台可升降、
 * 无人机可起降。几何在构建时一次性生成，运行时只做刚体变换，避免每帧重建顶点。
 *
 * 约定：
 * - 坐标单位为米，原点位于机巢地面中心，Y 轴向上；
 * - 每个面都带局部外法线，用于背面剔除与朗伯着色；
 * - 每块网格绑定一个运动锚点（{@link SceneAnchor}），由渲染层按当前动画参数变换。
 */

/** 材质角色。 */
export enum SceneRole {
  Body = 0,
  BodyAlt = 1,
  Dark = 2,
  Hatch = 3,
  HatchAlt = 4,
  Platform = 5,
  Accent = 6,
  DroneBody = 7,
  DroneDark = 8,
  DroneArm = 9,
  Beacon = 10,
  /** 状态指示灯：颜色随充电 / 急停动态变化。 */
  Signal = 11
}

/** 材质角色数量，供色板预生成明暗档位。 */
export const SCENE_ROLE_COUNT: number = 12;

/** 运动锚点：决定网格跟随哪个活动部件。 */
export enum SceneAnchor {
  Static = 0,
  HatchLeft = 1,
  HatchRight = 2,
  Platform = 3,
  Drone = 4,
  Rotor0 = 5,
  Rotor1 = 6,
  Rotor2 = 7,
  Rotor3 = 8
}

/** 锚点数量。 */
export const SCENE_ANCHOR_COUNT: number = 9;

/** 一个凸多边形面。 */
export class SceneFace {
  /** 顶点索引，按顺序围成多边形。 */
  indices: number[] = [];
  /** 局部坐标下的外法线。 */
  nx: number = 0;
  ny: number = 1;
  nz: number = 0;
}

/** 一块可独立运动的网格。 */
export class SceneMesh {
  /** 运动锚点。 */
  anchor: number = SceneAnchor.Static;
  /** 材质角色。 */
  role: number = SceneRole.Body;
  /** 顶点坐标，按 x、y、z 连续排列。 */
  verts: number[] = [];
  /** 面列表。 */
  faces: SceneFace[] = [];
  /** 自转中心 X（螺旋桨用）。 */
  pivotX: number = 0;
  /** 自转中心 Z（螺旋桨用）。 */
  pivotZ: number = 0;

  /**
   * 追加一个四边形面。
   *
   * @param a 顶点序号
   * @param b 顶点序号
   * @param c 顶点序号
   * @param d 顶点序号
   * @param nx 外法线 X
   * @param ny 外法线 Y
   * @param nz 外法线 Z
   */
  addQuad(a: number, b: number, c: number, d: number, nx: number, ny: number, nz: number): void {
    const face: SceneFace = new SceneFace();
    face.indices = [a, b, c, d];
    face.nx = nx;
    face.ny = ny;
    face.nz = nz;
    this.faces.push(face);
  }

  /**
   * 追加一个多边形面。
   *
   * @param indices 顶点序号
   * @param nx 外法线 X
   * @param ny 外法线 Y
   * @param nz 外法线 Z
   */
  addPolygon(indices: number[], nx: number, ny: number, nz: number): void {
    const face: SceneFace = new SceneFace();
    face.indices = indices;
    face.nx = nx;
    face.ny = ny;
    face.nz = nz;
    this.faces.push(face);
  }
}

/** 几何拼装工具。 */
export class SceneGeometry {
  /**
   * 追加一个长方体（可绕自身中心旋转）。
   *
   * @param mesh 目标网格
   * @param cx 中心 X
   * @param cy 中心 Y
   * @param cz 中心 Z
   * @param width 宽（X）
   * @param height 高（Y）
   * @param depth 深（Z）
   * @param rotY 绕 Y 轴旋转角（弧度）
   */
  static addBox(mesh: SceneMesh, cx: number, cy: number, cz: number,
    width: number, height: number, depth: number, rotY: number = 0): void {
    const hw: number = width / 2;
    const hh: number = height / 2;
    const hd: number = depth / 2;
    const cosA: number = Math.cos(rotY);
    const sinA: number = Math.sin(rotY);
    const base: number = mesh.verts.length / 3;
    const corners: number[] = [
      -hw, -hh, -hd,
      hw, -hh, -hd,
      hw, hh, -hd,
      -hw, hh, -hd,
      -hw, -hh, hd,
      hw, -hh, hd,
      hw, hh, hd,
      -hw, hh, hd
    ];
    for (let i: number = 0; i < 8; i++) {
      const x: number = corners[i * 3];
      const y: number = corners[i * 3 + 1];
      const z: number = corners[i * 3 + 2];
      mesh.verts.push(cx + x * cosA + z * sinA, cy + y, cz - x * sinA + z * cosA);
    }
    SceneGeometry.pushBoxFaces(mesh, base, cosA, sinA);
  }

  /**
   * 追加长方体六个面（法线随旋转角一并旋转）。
   *
   * @param mesh 目标网格
   * @param base 首个顶点序号
   * @param cosA 旋转角余弦
   * @param sinA 旋转角正弦
   */
  private static pushBoxFaces(mesh: SceneMesh, base: number, cosA: number, sinA: number): void {
    // +Z / -Z
    mesh.addQuad(base + 4, base + 5, base + 6, base + 7,
      sinA, 0, cosA);
    mesh.addQuad(base + 1, base + 0, base + 3, base + 2,
      -sinA, 0, -cosA);
    // -X / +X
    mesh.addQuad(base + 0, base + 4, base + 7, base + 3,
      -cosA, 0, sinA);
    mesh.addQuad(base + 5, base + 1, base + 2, base + 6,
      cosA, 0, -sinA);
    // +Y / -Y
    mesh.addQuad(base + 3, base + 2, base + 6, base + 7, 0, 1, 0);
    mesh.addQuad(base + 0, base + 1, base + 5, base + 4, 0, -1, 0);
  }

  /**
   * 追加一个沿 Y 轴的圆柱。
   *
   * @param mesh 目标网格
   * @param cx 中心 X
   * @param cy 中心 Y
   * @param cz 中心 Z
   * @param radiusTop 顶面半径
   * @param radiusBottom 底面半径
   * @param height 高
   * @param segments 分段数
   */
  static addCylinder(mesh: SceneMesh, cx: number, cy: number, cz: number,
    radiusTop: number, radiusBottom: number, height: number, segments: number): void {
    const base: number = mesh.verts.length / 3;
    const y0: number = cy - height / 2;
    const y1: number = cy + height / 2;
    for (let i: number = 0; i < segments; i++) {
      const angle: number = i * Math.PI * 2 / segments;
      const cosA: number = Math.cos(angle);
      const sinA: number = Math.sin(angle);
      mesh.verts.push(cx + radiusBottom * cosA, y0, cz + radiusBottom * sinA);
      mesh.verts.push(cx + radiusTop * cosA, y1, cz + radiusTop * sinA);
    }
    for (let i: number = 0; i < segments; i++) {
      const next: number = (i + 1) % segments;
      const mid: number = (i + 0.5) * Math.PI * 2 / segments;
      mesh.addQuad(base + i * 2, base + next * 2, base + next * 2 + 1, base + i * 2 + 1,
        Math.cos(mid), 0, Math.sin(mid));
    }
    const top: number[] = [];
    const bottom: number[] = [];
    for (let i: number = 0; i < segments; i++) {
      top.push(base + i * 2 + 1);
      bottom.push(base + (segments - 1 - i) * 2);
    }
    mesh.addPolygon(top, 0, 1, 0);
    mesh.addPolygon(bottom, 0, -1, 0);
  }
}

/**
 * 机巢 + 无人机整机白模。
 *
 * 尺寸沿用产品演示的工业比例，保证与参考稿观感一致。
 */
export class NestSceneModel {
  /** 全部网格。 */
  meshes: SceneMesh[] = [];
  /** 面总数，用于预分配渲染缓冲。 */
  faceCount: number = 0;

  /**
   * 构建整机白模。
   *
   * @returns 白模实例
   */
  static build(): NestSceneModel {
    const model: NestSceneModel = new NestSceneModel();
    model.buildDock();
    model.buildDrone();
    let total: number = 0;
    for (const mesh of model.meshes) {
      total += mesh.faces.length;
    }
    model.faceCount = total;
    return model;
  }

  /**
   * 新建网格并入册。
   *
   * @param role 材质角色
   * @param anchor 运动锚点
   * @returns 新网格
   */
  private mesh(role: number, anchor: number): SceneMesh {
    const mesh: SceneMesh = new SceneMesh();
    mesh.role = role;
    mesh.anchor = anchor;
    this.meshes.push(mesh);
    return mesh;
  }

  /** 构建机巢本体。 */
  private buildDock(): void {
    const bodyY: number = 0.655;
    const rimY: number = 1.15;
    // 舱盖抬高 1cm，避免与顶部压边上表面共面（共面会产生闪烁与"穿模"观感）
    const panelY: number = 1.215;
    const panelW: number = 1.0;
    const panelD: number = 1.95;

    // 底座
    const base: SceneMesh = this.mesh(SceneRole.Dark, SceneAnchor.Static);
    SceneGeometry.addBox(base, 0, 0.09, 0, 3.7, 0.18, 2.6);
    SceneGeometry.addBox(base, 0, 0.205, 0, 3.6, 0.05, 2.5);

    // 机身四壁（顶面开口）
    const walls: SceneMesh = this.mesh(SceneRole.Body, SceneAnchor.Static);
    SceneGeometry.addBox(walls, 0, bodyY, 1.055, 3.4, 0.95, 0.09);
    SceneGeometry.addBox(walls, 0, bodyY, -1.055, 3.4, 0.95, 0.09);
    SceneGeometry.addBox(walls, -1.655, bodyY, 0, 0.09, 0.95, 2.2);
    SceneGeometry.addBox(walls, 1.655, bodyY, 0, 0.09, 0.95, 2.2);

    // 内腔底
    const floor: SceneMesh = this.mesh(SceneRole.Dark, SceneAnchor.Static);
    SceneGeometry.addBox(floor, 0, 0.24, 0, 3.22, 0.06, 2.02);

    // 顶面静态压边
    const rim: SceneMesh = this.mesh(SceneRole.BodyAlt, SceneAnchor.Static);
    SceneGeometry.addBox(rim, 1.35, rimY, 0, 0.70, 0.05, panelD);
    SceneGeometry.addBox(rim, -1.35, rimY, 0, 0.70, 0.05, panelD);
    SceneGeometry.addBox(rim, 0, rimY, 1.0375, 3.4, 0.05, 0.125);
    SceneGeometry.addBox(rim, 0, rimY, -1.0375, 3.4, 0.05, 0.125);

    // 舱内灯带（开盖后成为视觉重点）
    const strips: SceneMesh = this.mesh(SceneRole.Accent, SceneAnchor.Static);
    SceneGeometry.addBox(strips, 0, 1.02, 0.965, 2.86, 0.016, 0.016);
    SceneGeometry.addBox(strips, 0, 1.02, -0.965, 2.86, 0.016, 0.016);
    SceneGeometry.addBox(strips, 1.5, 1.02, 0, 0.016, 0.016, 1.9);
    SceneGeometry.addBox(strips, -1.5, 1.02, 0, 0.016, 0.016, 1.9);

    // 左右滑移舱盖
    const left: SceneMesh = this.mesh(SceneRole.Hatch, SceneAnchor.HatchLeft);
    SceneGeometry.addBox(left, -panelW / 2, panelY, 0, panelW, 0.06, panelD);
    const leftRib: SceneMesh = this.mesh(SceneRole.HatchAlt, SceneAnchor.HatchLeft);
    SceneGeometry.addBox(leftRib, -panelW / 2, panelY + 0.034, panelD / 2 - 0.12, panelW - 0.06, 0.012, 0.10);
    SceneGeometry.addBox(leftRib, -panelW / 2, panelY + 0.034, -panelD / 2 + 0.12, panelW - 0.06, 0.012, 0.10);

    const right: SceneMesh = this.mesh(SceneRole.Hatch, SceneAnchor.HatchRight);
    SceneGeometry.addBox(right, panelW / 2, panelY, 0, panelW, 0.06, panelD);
    const rightRib: SceneMesh = this.mesh(SceneRole.HatchAlt, SceneAnchor.HatchRight);
    SceneGeometry.addBox(rightRib, panelW / 2, panelY + 0.034, panelD / 2 - 0.12, panelW - 0.06, 0.012, 0.10);
    SceneGeometry.addBox(rightRib, panelW / 2, panelY + 0.034, -panelD / 2 + 0.12, panelW - 0.06, 0.012, 0.10);

    // 升降台与升降柱
    const platform: SceneMesh = this.mesh(SceneRole.Platform, SceneAnchor.Platform);
    SceneGeometry.addCylinder(platform, 0, 0.52, 0, 0.56, 0.56, 0.05, 16);
    const column: SceneMesh = this.mesh(SceneRole.Dark, SceneAnchor.Platform);
    SceneGeometry.addCylinder(column, 0, 0.07, 0, 0.09, 0.09, 0.9, 8);

    // 气象杆与云台：立在底座上、机身外侧，避免穿进侧壁
    const mast: SceneMesh = this.mesh(SceneRole.BodyAlt, SceneAnchor.Static);
    SceneGeometry.addCylinder(mast, -1.76, 1.155, -1.02, 0.022, 0.026, 1.9, 6);
    SceneGeometry.addCylinder(mast, -1.76, 1.33, -0.95, 0.055, 0.055, 0.12, 6);

    // 机身装饰：水平分缝 + 侧向散热格栅
    const trim: SceneMesh = this.mesh(SceneRole.Dark, SceneAnchor.Static);
    SceneGeometry.addBox(trim, 0, 0.95, 1.101, 3.4, 0.012, 0.012);
    SceneGeometry.addBox(trim, 0, 0.95, -1.101, 3.4, 0.012, 0.012);
    for (let i: number = 0; i < 4; i++) {
      SceneGeometry.addBox(trim, 1.703, 0.82, -0.39 + i * 0.26, 0.012, 0.24, 0.15);
    }

    // 状态指示：沿机身上沿一圈灯带，任何视角都能看到当前状态色
    const signal: SceneMesh = this.mesh(SceneRole.Signal, SceneAnchor.Static);
    SceneGeometry.addBox(signal, 0, 1.015, 1.1035, 3.3, 0.028, 0.012);
    SceneGeometry.addBox(signal, 0, 1.015, -1.1035, 3.3, 0.028, 0.012);
    SceneGeometry.addBox(signal, -1.7035, 1.015, 0, 0.012, 0.028, 2.15);
    SceneGeometry.addBox(signal, 1.7035, 1.015, 0, 0.012, 0.028, 2.15);

    // 顶部信标：立在底座右前角、机身外侧，避免被滑移舱盖扫到
    SceneGeometry.addBox(trim, 1.76, 0.22, 1.19, 0.11, 0.03, 0.11);
    const beacon: SceneMesh = this.mesh(SceneRole.Signal, SceneAnchor.Static);
    SceneGeometry.addCylinder(beacon, 1.76, 0.285, 1.19, 0.05, 0.05, 0.10, 8);
  }

  /** 构建无人机。 */
  private buildDrone(): void {
    const arm: SceneMesh = this.mesh(SceneRole.DroneArm, SceneAnchor.Drone);
    const body: SceneMesh = this.mesh(SceneRole.DroneBody, SceneAnchor.Drone);
    const dark: SceneMesh = this.mesh(SceneRole.DroneDark, SceneAnchor.Drone);

    // 机身
    SceneGeometry.addBox(body, 0, 0, 0, 0.34, 0.095, 0.24);
    SceneGeometry.addBox(dark, 0, 0.062, 0, 0.30, 0.035, 0.20);
    // 前部云台
    SceneGeometry.addBox(dark, 0, -0.062, 0.08, 0.07, 0.06, 0.06);

    // 交叉机臂
    SceneGeometry.addBox(arm, 0, 0.012, 0, 0.52, 0.026, 0.034, Math.PI / 4);
    SceneGeometry.addBox(arm, 0, 0.012, 0, 0.52, 0.026, 0.034, -Math.PI / 4);

    // 电机、螺旋桨、起落架
    const offset: number = 0.1838;
    const motorPos: number[] = [offset, offset, -offset, offset, offset, -offset, -offset, -offset];
    for (let i: number = 0; i < 4; i++) {
      const mx: number = motorPos[i * 2];
      const mz: number = motorPos[i * 2 + 1];
      SceneGeometry.addCylinder(dark, mx, 0.028, mz, 0.028, 0.032, 0.045, 6);

      const rotor: SceneMesh = this.mesh(SceneRole.DroneDark, SceneAnchor.Rotor0 + i);
      rotor.pivotX = mx;
      rotor.pivotZ = mz;
      SceneGeometry.addBox(rotor, mx, 0.056, mz, 0.30, 0.005, 0.022);
      SceneGeometry.addCylinder(rotor, mx, 0.062, mz, 0.018, 0.018, 0.014, 6);

      SceneGeometry.addBox(dark, mx * 0.55, -0.095, mz * 0.55, 0.018, 0.09, 0.018);
    }
    SceneGeometry.addBox(dark, 0.1, -0.135, 0, 0.022, 0.014, 0.30);
    SceneGeometry.addBox(dark, -0.1, -0.135, 0, 0.022, 0.014, 0.30);
  }
}