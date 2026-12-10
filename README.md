# 无人机机巢管控系统 · HarmonyOS 原生重构版

基于 **ArkTS / ArkUI** 的纯原生鸿蒙应用。界面、数据、状态管理与持久化全部使用 HarmonyOS 原生能力实现，工程内不包含 WebView、HTML、CSS、JavaScript 页面代码，也不复用原网页工程的任何资源与逻辑。

- 应用版本：`2.2.0`
- Bundle Name：`com.example.uavnest`
- 目标 SDK：HarmonyOS `26.0.0`（API 26）
- 设备类型：phone / tablet

## 一、功能

| 模块 | 能力 |
| --- | --- |
| 登录 / 注册 | 底部登录面板、账号密码校验、记住登录、失败次数锁定、注册后回填登录 |
| 首页 | 8 项运行指标、状态筛选、搜索、一键自检、刷新、下拉刷新（各页签通用）、机巢卡片（含电量）、长按删除、多选删除（增删设备仅管理员）；标题栏「四点」更多按钮为系统式下拉菜单（添加机巢 / 搜索机巢 / 多选删除），告警页同款菜单提供全部标记已读与多选删除 |
| 地图 | 高德地图 SDK 真实底图与卫星图切换（未配置 Key 时回退内置示意地图）、按经纬度打点、状态图例、选中弹卡、当前位置定位、全屏地图、全屏毛玻璃机巢列表、附近机巢列表 |
| 告警 | 全部 / 未处理 / 已处理筛选、展开详情、标记已读、处理完成、全部已读、删除 |
| 我的 | 账号卡、统计、通知开关、深色模式 / 跟随系统、日志 / 用户入口、关于、退出 |
| 机巢详情 | 上方产品白模三维视图（舱盖滑移 / 升降台 / 起降联动，可拖动旋转、双指缩放）、下方对应按钮、温度 / 湿度 / 光照 / 舱盖 / 充电 + 电量 / 坐标六项读数、设备信息、开舱 / 关舱 / 起飞 / 降落 / 充电 / 急停（二次确认）、AUTO 二次确认、指令回执 |
| 后台日志 | 本地审计日志、管理员清空、历史日志按文案表实时渲染 |
| 用户管理 | 账号列表、角色标识、密码隐藏、管理员修改账号 |
| 设备接入 | 我的 → 设备接入：填写 EMQX 地址 / 端口 / 账号 / 设备 ID，MQTT 3.1.1 直连（CONNECT/SUBSCRIBE/PUBLISH，QoS 0/1，KeepAlive 60s），断线按 1→2→4…30 秒退避重连；配置持久化，启动自动连接 |
| 传感器详情 | 列表展示温度、湿度、光照、烟雾浓度、水浸、六轴 X/Y/Z 倾角与合矢量、门磁、人体红外、舱盖与充电实时值，每项标注阈值；超阈值整行转警示色并标「超阈值」，未上报字段显示 `--` |

演示账号：`admin / 123456`（管理员）、`user / 123456`（普通用户）。

## 二、原生架构

```text
entry/src/main/ets
├── entryability/EntryAbility.ets   应用入口：初始化仓库、跟随系统深浅色、接入沉浸式窗口
├── pages/Index.ets                 根页面：会话、数据快照、全屏浮层编排
├── model/                          领域模型与 DTO（账号、机巢、告警、日志、指令）
├── data/                           Preferences 封装、数据仓库、演示种子数据
├── viewmodel/                      首页统计、筛选、地图投影、三维演示句柄等纯计算逻辑
├── scene/                          机巢白模：程序化几何、软件渲染、动画状态机
├── views/                          业务页面（首页 / 地图 / 告警 / 我的 / 详情 / 日志 / 用户）
├── components/                     可复用 ArkUI 组件与公共页面容器 PageScaffold
├── theme/                          语义化色板、间距尺寸、状态色
└── common/                         常量、校验、格式化、日志、窗口控制与安全区
```

数据流：`EntryAbility` 初始化 `AppRepository` → `Index` 读取快照并下发 → 子页面只负责展示与回调 → 操作统一回到 `AppRepository` 执行并持久化 → `Index` 重新拉取快照触发刷新。

### 2.1 沉浸式与安全区

窗口层在 `EntryAbility` 启动时统一接入（`common/WindowChrome.ets`）：

- `setWindowLayoutFullScreen(true)` + 透明状态栏 / 导航栏背景，页面底色延伸到屏幕边缘；
- 读取 `TYPE_SYSTEM`、`TYPE_NAVIGATION_INDICATOR`、`TYPE_CUTOUT` 避让区，用 `UIContext.px2vp` 换算成 vp 后写入 AppStorage（`safeAreaTop` / `safeAreaBottom` / `safeAreaLeft` / `safeAreaRight`）；
- 监听 `avoidAreaChange` 与 `windowSizeChange`，窗口销毁（`onWindowStageDestroy`）时解除；
- 系统栏前景按页面底色亮度选择黑白；登录、弹窗等全屏遮罩出现时临时切浅色，保证时间、电量可读。

页面统一继承公共容器 `components/PageScaffold.ets`：

- `header` 自动让出状态栏 / 挖孔高度；
- `scrollable: true` 时内容从底部手势区背后经过，末尾自动留白，最后一项可完整滚出；
- `footer` 用于底部固定按钮条，自动避开手势区且不与内容区重复留白；`scrollable: false` 供自建 `List` 页面使用。

普通页面只需：

```ts
PageScaffold({
  header: this.pageHeader.bind(this),
  content: this.pageContent.bind(this)
})
```

`@BuilderParam` 会以子组件 `this` 调用，因此必须 `bind(this)`，否则构建函数读不到页面自身状态。

特殊页面单独适配：地图全屏（`bindContentCover`）自行避让顶部与底部；登录、添加机巢等底部弹层读取 `safeAreaBottom`；`showAlertDialog`、`bindMenu` 等系统组件已处理避让，不再重复加内边距。

### 2.2 悬浮 Tab Bar 与系统沉浸光感

一级页签容器 `views/shell/MainShell.ets` 使用 `HdsTabs`（`@kit.UIDesignKit`）：

- `barPosition(BarPosition.End)` + `barOverlap(true)`，底栏叠在页签内容之上，不占内容布局；
- `barFloatingStyle` 只配置底部间距与 `systemMaterialEffect`（`IMMERSIVE` + `ADAPTIVE`），**不设置** `barBackgroundColor` / `barBackgroundBlurStyle` / `barBackgroundStyle`，避免自绘底色或模糊盖住系统材质；
- 每个 `TabContent` 内的 `Scroll` 铺满页签高度，底部留白（`CONTENT_BOTTOM_SPACE + safeAreaBottom`）放在滚动内容末尾，最后一项可完整滚到悬浮底栏上方并正常点击；
- 悬浮底栏的 `barBottomMargin` 复用 `safeAreaBottom`，避开系统手势区；
- `common/DeviceCapabilities.ets` 运行时检查 HDS syscap、API 版本、设备形态与沉浸材质能力，不支持时回退普通 `Tabs`（同样保留页签、图标、选中态与路由行为）；
- 应用内手动切换深浅色时通过 `ApplicationContext.setColorMode` 同步应用级颜色模式，保证 HDS 系统材质跟随应用主题，而非仅跟随系统。

### 2.3 API 26 系统沉浸材质与对话框动画

工程已升级到 HarmonyOS `26.0.0`（API 26），新增 `common/AppMaterial.ets` 统一管理系统材质：

- 使用 `uiMaterial.isImmersiveMaterialSupported()` 探测沉浸材质能力，用 `uiMaterial.getGlobalMaterialLevel()` 读取设备算力等级；
- `new uiMaterial.ImmersiveMaterial({ ... })` 配置 `ImmersiveStyle`（面板 REGULAR、菜单 THIN）、`applyShadow`、`interactive`（按压形变）与 `lightEffect`（光感反馈），低算力设备自动关闭交互形变以保帧率；
- 登录面板、添加机巢面板、编辑账号弹窗、标题栏「四点」按钮与下拉菜单、系统确认/关于对话框统一通过 `systemMaterial(...)` 接入；
- 不支持沉浸材质时返回 `uiMaterial.Material.empty`，面板保留原有实色背景与阴影，不影响旧设备显示；
- 系统对话框统一使用 `transition` 缩放 + 淡入淡出动画，替代默认生硬弹出；
- 设备日志会输出 `Immersive material supported=..., level=...`，便于现场确认材质是否生效。

> 注：`uiMaterial` 的交互形变与光感强度由设备算力等级决定。本次验证的平板为 `SMOOTH`（低算力）等级，下拉菜单与对话框可看到材质和模糊，大面板保持实色回退；高算力设备会自动启用更明显的材质、按压形变与光感反馈。

### 2.4 滚动沉浸标题栏（HDS 原生）

公共容器 `components/PageScaffold.ets` 已迁移到 HDS 原生标题栏：

- 使用 `HdsNavigation` + `titleBar` 的原生 `title / subTitle / backIcon / menu`，不再自绘标题行；
- `titleBar.style.scrollEffectOpts` 配置 `enableScrollEffect: true`、`scrollEffectType: ScrollEffectType.GRADIENT_BLUR`，模糊边界柔和，不会出现固定高度模糊层的分割线；
- `bindToScrollable(...)` 绑定页面真实使用的 `Scroller`：容器内置 `Scroll` 直接绑定自身，自建 `List` 页面传入 `pageScrollers`，`MainShell` 传入四个页签的 `Scroller` 数组；
- 内容铺满整页并延伸到标题栏背后，首屏留白放在滚动内容内部：`MainShell` 使用 `safeTop + 88vp`，日志 / 用户列表使用固定 `100vp` 的列表首项占位，留白随内容滚走；
- 标题栏右侧的自定义操作（四点菜单、选择模式、日志“清空”、传感器刷新）通过 `titleBar.content.stackBuilder` 叠加，标题/返回由 HDS 负责；
- `mode(NavigationMode.Stack)` + `avoidLayoutSafeArea` 保证平板全宽、标题栏避开状态栏；`enableComponentSafeArea: false` 让内容可以滚到标题栏背后。

已接入页面：首页 / 地图 / 告警 / 我的四个页签（`MainShell`）、后台日志与用户管理（自建 `List`）、机巢详情 / 传感器详情 / 设备接入设置（容器内置 `Scroll`）。

### 2.5 首页视觉升级

首页在保留 HDS 沉浸标题栏、`GRADIENT_BLUR`、`safeTop + 56vp` 顶部规则的前提下改成监控大屏布局：

- `HomeBanner`：4 张本地场景图，`Swiper` 自动轮播 + 手势滑动 + 左右切换按钮 + 自定义指示点；拖动时暂停自动轮播；
- `HomeStatCard`：设备总数、在线运行、告警设备、充电中四张分色统计卡，宽度 ≥ 600vp 时 4 列 + 环境/重点机巢双栏，手机窄屏为 2×2 + 单列；
- `EnvOverviewCard`：用真实机巢温度绘制折线，展示平均温度 / 湿度 / 光照；没有历史遥测时不伪造 24 小时曲线；
- `FeaturedNestCard`：告警优先选取重点机巢，使用 `NestSceneView` 真实 3D 渲染，指标与详情跳转沿用原逻辑；
- 标题栏右侧新增 MQTT 状态胶囊、扫码按钮与更多菜单；扫码使用 `@kit.ScanKit`，需 `ohos.permission.CAMERA`；
- 原有搜索、筛选、全量机巢列表、多选、长按删除、一键自检、刷新状态全部保留。

Banner 图片来自 Unsplash，仅用于演示，路径 `entry/src/main/resources/base/media/home_banner_*.jpg`：

- `home_banner_1.jpg`：photo-1473968512647-3e447244af8f
- `home_banner_2.jpg`：photo-1508614589041-895b88991e3e
- `home_banner_3.jpg`：photo-1527977966376-1c8408f9f108
- `home_banner_4.jpg`：photo-1506947411487-a56738267384

## 三、代码规范

重构时按华为 / OpenHarmony 应用开发规范落地：

- **纯 ArkTS**：无 Web 组件、无 `any`、无 `console`，统一使用 `@kit.*` 导入。
- **分层清晰**：模型、仓储、视图模型、页面、组件、主题、文案各司其职，页面不直接读写持久化。
- **强类型模型**：状态、模式、舱盖、充电、告警等级、日志类型、指令等全部使用枚举，杜绝魔法字符串。
- **数据与文案分离**：文案直接内联在组件中（已移除多语言层），界面只用模型与格式化函数产出的文本，历史日志也按下发数据实时渲染。
- **语义化主题**：界面只使用 `ColorScheme` 语义色（surface / textPrimary / accent 等），深浅色一键切换。
- **统一尺寸**：间距、圆角、字号、控件高度集中在 `Dimens`，避免散落的魔法数字。
- **复用组件**：按钮、输入框、状态标签、指标磁贴、设置行、空状态、Toast 等全部组件化；页面统一使用 `PageScaffold` 继承沉浸式布局与安全区避让。
- **健壮性**：存储异常、窗口 API 异常均记录 HiLog；表单校验返回枚举而非文案；删除机巢时同步清理关联告警；会话 12 小时过期后自动退出；机巢 / 告警数据损坏时回退演示数据。
- **文档注释**：公开类、方法、字段均带 JSDoc，关键流程有中文说明。

## 四、持久化

使用 `@kit.ArkData` 的 Preferences（数据库名 `uav_nest_pro`）保存：

- 账号与会话（可配置“记住登录状态”）
- 机巢、告警、审计日志
- 主题、通知开关
- 登录失败次数与锁定截止时间

首次启动自动写入 6 台演示机巢、6 条演示告警与 2 个内置账号。密码仅用于本地演示，正式项目必须改为服务端鉴权与密码哈希。

## 五、高德地图接入

地图模块使用高德开放平台 **HarmonyOS NEXT 地图 SDK**（`@amap/amap_lbs_map3d`），通过 ohpm 引入，
`entry/oh-package.json5` 中的依赖如下：

```json5
"dependencies": {
  "@amap/amap_lbs_common": "11.2.101",
  "@amap/amap_lbs_map3d": "11.2.101"
}
```

### 5.1 配置 Key

1. 在高德开放平台控制台创建应用，添加 Key 时服务平台选择 **HarmonyOS**；
2. AppID 填写 `应用包名_签名指纹`，包名取 `AppScope/app.json5` 的 `com.example.uavnest`，
   签名指纹必须与 HAP 的实际签名证书一致（未签名 HAP 无法通过鉴权）；
3. 把 Key 填入 `entry/src/main/ets/common/AmapConfig.ets` 的 `API_KEY`。

### 5.2 运行行为

| Key 状态 | 地图表现 |
| --- | --- |
| 已配置且鉴权通过 | 高德真实底图；机巢按经纬度打点，标记颜色跟随在线 / 告警 / 充电 / 离线状态；点击标记弹出机巢卡片；右侧按钮依次为全屏、卫星图、定位当前位置、复位全部机巢、放大、缩小；深色模式自动切换夜景底图（卫星图模式除外） |
| 未配置（默认） | 回退到内置示意地图，交互与旧版本一致，不加载任何高德资源 |

权限已在 `entry/src/main/module.json5` 声明：`ohos.permission.INTERNET`、`ohos.permission.GET_NETWORK_INFO`，
以及定位相关的 `ohos.permission.LOCATION`、`ohos.permission.APPROXIMATELY_LOCATION`（用户授权，首次点击定位时弹窗申请）。

### 5.3 定位与全屏

- **定位当前位置**：点击准星按钮后申请定位权限，调用系统定位（WGS-84），用高德 `CoordinateConverter` 转为 GCJ-02
  后把相机移到当前位置（缩放 16 级），并打开高德定位图层显示蓝点；权限被拒或定位服务未开启时以 Toast 提示。
- **全屏地图**：地图卡片右上角的扩展按钮会以全屏模态打开同一份地图数据，顶部提供退出按钮与标题，
  右侧保留卫星图 / 定位 / 复位 / 缩放按钮，底部是可展开、收起的**毛玻璃机巢列表**（`backgroundEffect` 高斯模糊），
  点击列表行会选中机巢并把相机移到该机巢；按系统返回键同样可退出。
- 全屏切换会重建地图实例（高德 `MapView` 不支持跨容器复用），相机会重新适配全部机巢。

### 5.4 隐私合规

高德要求 `updatePrivacyShow` / `updatePrivacyAgree` 在 `MapViewManager` 实例化（地图页首次渲染）之前调用，
当前在 `EntryAbility.prepareAmap()` 中完成。演示工程未实现独立隐私弹窗，**正式产品必须先弹出隐私弹窗、
取得用户同意后再调用 `updatePrivacyAgree`**，并在隐私政策中披露高德 SDK 及其
[隐私权政策](https://lbs.amap.com/home/privacy/)。

### 5.5 限制

- 高德 SDK 随包仅提供 **arm64-v8a** 原生库，需在真机（phone / tablet）运行，Previewer 与 x86 模拟器不支持地图渲染；
- 集成后 HAP 体积增加约 30MB（原生库 + 底图资源），未配置 Key 时这部分体积依然存在；
- 机巢经纬度按 **GCJ-02** 坐标处理，若设备上报 WGS-84 坐标需先做坐标转换；
- 定位依赖系统定位服务与用户授权，设备未开定位时会提示「定位失败」。

## 六、机巢三维白模

机巢详情页上半部分是「产品白模」三维视图：白模 + 轨道相机 + 舱盖滑移 / 升降台 / 起降动画，
自上而下依次是三维画面、状态文案、对应按钮，全部是本工程原生实现。

### 6.1 为什么不用 WebView / Three.js

参考演示用的是 WebGL + Three.js。本工程约定纯 ArkTS、离线可用、不引入 Web 容器，
因此把同一套效果落到 **Canvas 2D 软件渲染**：

| 层 | 文件 | 职责 |
| --- | --- | --- |
| 几何 | `scene/SceneModel.ets` | 用长方体 / 圆柱拼出机巢与无人机，每个面带外法线，网格绑定运动锚点 |
| 渲染 | `scene/SceneRenderer.ets` | 轨道相机 → 刚体变换 → 背面剔除 → 透视投影 → 深度排序 → 多边形填充，约 350 个面 |
| 配色 | `scene/ScenePalette.ets` | 每种材质预生成 12 档明暗色，按法线与光照点积取档，贴合深浅色主题 |
| 动画 | `scene/SceneState.ets` | 意图状态机（开舱 / 关舱 / 起飞 / 降落 / 充电 / 急停 / 迫降）+ 指数缓动 |
| 视图 | `components/NestSceneView.ets` | Canvas 组件、手势、自适应帧率、状态胶囊 |

### 6.2 交互

| 待机（舱盖关闭 · 绿灯） | 开舱待飞（升降台升起） | 充电中（琥珀灯带） | 急停迫降（红灯） |
| --- | --- | --- | --- |
| ![待机](docs/nest-3d-idle.jpg) | ![开舱待飞](docs/nest-3d-open.jpg) | ![充电中](docs/nest-3d-charging.jpg) | ![急停](docs/nest-3d-estop.jpg) |

- 单指拖动旋转、双指捏合缩放、右上「复位视角」回到默认机位；右上「自动旋转」开关控制空闲时是否缓慢自转，
  拖拽或缩放会把手势接管过去并自动关掉开关，重新点亮即可继续自转。
- 按钮与画面联动：开舱 = 开盖 + 升台；**关舱 = 收台 + 合盖，飞机在空中时只收舱、原地悬停，
  不会被舱盖一起带下来**；起飞依次完成开盖 → 升台 → 爬升悬停；降落会先把舱盖打开、升降台
  升到位，再让飞机落回平台，最后收台合盖。
- 状态里的「高度」以升降台最低位为基准：台面升降时数值保持稳定，不会因为收舱而跳动。
- 状态灯（机身上沿一圈灯带 + 底座信标）随指令变色：待机绿色、充电琥珀色呼吸、飞行蓝色、
  急停红色快闪；急停等于切断动力，无人机会**直接坠落砸到平台上**并停转螺旋桨，
  状态显示「急停 · 动力中断，无人机已迫降」，直到下一条指令解除。
- 动作只会在指令真正下发后开始（权限校验、AUTO 模式确认都通过），取消确认不会出现
  「画面动了、指令没发」的错位；舱盖状态仍以机巢数据为准，遥测刷新时会自动校准。

### 6.3 性能

软件光栅化全部跑在 UI 线程，因此做了三层保护，避免拖累列表滑动：

- **自限速**：目标 24fps，帧内时间不足则整帧跳过（系统定时器可能被提到屏幕刷新率，
  只靠 `setInterval` 的参数不可靠，需按时间戳自行节流）；
- **滚动让路**：`Scroll.onScrollStart/onScrollStop` 上报滚动状态，滚动期间停止重绘；
- **离屏停止**：`onVisibleAreaChange` 监听可视比例，三维卡被滚出屏幕后彻底停止重绘。

绘制侧也做了取舍：只用填充不用描边（多边形沿重心外扩 0.5px 消缝，绘制调用减半）、
背面剔除、按面数上限预分配缓冲、状态灯色阶变化时才重建配色。

### 6.3 接真机

三维视图的数据来自机巢属性（`hatch` / `platform` / `altitude` 等），只要把 `SceneState` 的目标值改由
MQTT 遥测写入，渲染层不需要改动——三维视图始终是数据的显示器。
若要换成真实模型，可把 `SceneModel` 的程序化几何替换为 glTF 解析后的三角面，渲染管线沿用。

## 七、设备接入（MQTT）

开发板（RK2206 + 预置固件）通过 EMQX 上报，App 侧用一个自实现的 MQTT 3.1.1 客户端直连，
不引入第三方库：`link/MqttClient.ets`（报文编解码 + TCP 粘包处理）、`link/DeviceLink.ets`（主题订阅、
物模型解析、断线退避重连）。

### 7.1 主题与报文

主题根与 RK2206 固件一致（`park/eu/iot2401/group00`），在 `DeviceLink.TOPIC_ROOT` 中集中定义：

| 方向 | 主题 | 说明 |
| --- | --- | --- |
| 上行 | `park/eu/iot2401/group00/{deviceId}/properties/report` | 属性上报，QoS 0 |
| 上行 | `park/eu/iot2401/group00/{deviceId}/event/report` | 事件/告警上报 |
| 上行 | `park/eu/iot2401/group00/{deviceId}/status` | 在线状态（预留） |
| 下行 | `park/eu/iot2401/group00/{deviceId}/cmd` | 控制指令，QoS 1，带 `id` |
| 下行 | `park/eu/iot2401/group00/{deviceId}/cmd/reply` | 指令回执 |
| 下行 | `park/eu/iot2401/group00/{deviceId}/auto/config` | 阈值配置下发 |

属性报文示例（固件实际字段）：

```json
{"device_id":"nest01","timestamp":1733890000000,"temperature":26.4,"humidity":58,
 "illumination":320,"gas":42,"water_leak":false,"tilt":2.1,
 "lid_open":false,"human":false,"charge_status":"charging","mode":"auto"}
```

解析层对字段名做了别名兼容（`gas/smoke`、`illumination/illuminance/lux`、`tilt/tilt_x/angle_x`、
`charge_status/charging`、`human/pir` 等），字符串型开关量（`charging`/`idle`、`alarm`/`normal`）也会归一化。
**未上报的字段保持“未知”而不是填默认值**，界面上显示 `--`。

### 7.2 阈值与告警

阈值按机巢保存：温度上限 40 ℃（回差 3 ℃）、烟雾 `gas` 告警线 50（量纲与固件一致）、倾角 ±15°、
水浸使能默认开、上报周期 3 s。设备上报的 `event` 按类型（`over_temp` / `smoke` / `water_leak` /
`tilt` / `intrusion`）与级别（`critical` / `warning` / `info`）写入告警中心；同一设备同类型 60 秒内
只记一条，界面只展示设备给的级别，不在端上二次判定，避免双端标准不一致。

### 7.3 在手机上配置

我的 → 设备接入 → 填 `地址` / `端口`（默认 1883）/ `设备 ID`（与固件一致），点「保存并连接」。
没有开发板时可点「发送测试上报」：App 向自己的属性主题发一条样例数据，走完「编码 →  Broker → 订阅
→ 解析 → 入库 → 界面刷新」全链路，用于自查。

**设备自动发现**：连接后会同时订阅 `…/{deviceId}/properties/report` 与 `…/+/properties/report`。
若开发板上报的设备 ID 与手填不一致，App 会自动建档、把配置里的设备 ID 改成实际值（后续指令才发得对），
不需要手工「添加机巢」。首次连上会生成一条「开发板机巢」，多余的占位记录可以长按卡片删除。

## 八、构建

```bash
tools\build.cmd
```

脚本会自动执行 `ohpm install` 拉取高德 SDK 依赖，再调用 hvigor 打包；也可以手动执行：

```bash
ohpm install
hvigorw --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
```

产物：

```text
entry/build/default/outputs/default/entry-default-signed.hap     # 已配置签名时
entry/build/default/outputs/default/entry-default-unsigned.hap   # 未配置签名时
```

本机 `build-profile.json5` 已引用 `~/.ohos/config` 下的调试证书（含加密口令，仅本机可用，**不要提交到公开仓库**），
因此构建输出为可直接 `hdc install` 的 signed HAP。未配置 `signingConfigs` 的环境只能得到 unsigned HAP。
高德地图按「包名 + 签名公钥」鉴权，换签名证书会导致 AppID 变化，需要重新申请 Key。

## 八、说明

- 四个页签都支持下拉刷新（首页 / 告警 / 我的可直接下拉；地图页的底图卡片会接管拖拽用于平移地图，
  需从地图下方的列表或空白处下拉，或点标题栏的刷新按钮）。
- 地图优先使用高德 SDK；未配置 Key 时自动回退内置示意地图，标记按经纬度归一化排布。
- 应用启动时默认跟随系统深浅色；在“我的”中可手动选择主题，也可重新打开“跟随系统”。
- 新增 / 删除机巢、删除告警需要管理员角色；普通用户仍可查看与执行远程控制。
