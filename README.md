# 无人机机巢管控系统 · HarmonyOS 原生重构版

基于 **ArkTS / ArkUI** 的纯原生鸿蒙应用。界面、数据、状态管理与持久化全部使用 HarmonyOS 原生能力实现，工程内不包含 WebView、HTML、CSS、JavaScript 页面代码，也不复用原网页工程的任何资源与逻辑。

- 应用版本：`2.2.0`
- Bundle Name：`com.example.uavnest`
- 目标 SDK：HarmonyOS `6.1.1(24)`
- 设备类型：phone / tablet

## 一、功能

| 模块 | 能力 |
| --- | --- |
| 登录 / 注册 | 底部登录面板、账号密码校验、记住登录、失败次数锁定、注册后回填登录 |
| 首页 | 8 项运行指标、状态筛选、搜索、一键自检、刷新、机巢卡片（含电量）、长按删除、多选删除（增删设备仅管理员） |
| 地图 | 高德地图 SDK 真实底图与卫星图切换（未配置 Key 时回退内置示意地图）、按经纬度打点、状态图例、选中弹卡、当前位置定位、全屏地图、全屏毛玻璃机巢列表、附近机巢列表 |
| 告警 | 全部 / 未处理 / 已处理筛选、展开详情、标记已读、处理完成、全部已读、删除 |
| 我的 | 账号卡、统计、通知开关、深色模式 / 跟随系统、日志 / 用户入口、关于、退出 |
| 机巢详情 | 温度 / 湿度 / 光照 / 舱盖 / 充电 + 电量 / 坐标六项读数、设备信息、开舱 / 关舱 / 充电 / 急停（二次确认）、AUTO 二次确认、指令回执 |
| 后台日志 | 本地审计日志、管理员清空、历史日志按文案表实时渲染 |
| 用户管理 | 账号列表、角色标识、密码隐藏、管理员修改账号 |

演示账号：`admin / 123456`（管理员）、`user / 123456`（普通用户）。

## 二、原生架构

```text
entry/src/main/ets
├── entryability/EntryAbility.ets   应用入口：初始化仓库、跟随系统深浅色
├── pages/Index.ets                 根页面：会话、数据快照、全屏浮层编排
├── model/                          领域模型与 DTO（账号、机巢、告警、日志、指令）
├── data/                           Preferences 封装、数据仓库、演示种子数据
├── viewmodel/                      首页统计、筛选、地图投影等纯计算逻辑
├── views/                          业务页面（首页 / 地图 / 告警 / 我的 / 详情 / 日志 / 用户）
├── components/                     可复用 ArkUI 组件（按钮、输入框、卡片、状态标签等）
├── localization/                   中文文案表与文案 ID 枚举
├── theme/                          语义化色板、间距尺寸、状态色
└── common/                         常量、校验、格式化、日志、窗口样式
```

数据流：`EntryAbility` 初始化 `AppRepository` → `Index` 读取快照并下发 → 子页面只负责展示与回调 → 操作统一回到 `AppRepository` 执行并持久化 → `Index` 重新拉取快照触发刷新。

## 三、代码规范

重构时按华为 / OpenHarmony 应用开发规范落地：

- **纯 ArkTS**：无 Web 组件、无 `any`、无 `console`，统一使用 `@kit.*` 导入。
- **分层清晰**：模型、仓储、视图模型、页面、组件、主题、文案各司其职，页面不直接读写持久化。
- **强类型模型**：状态、模式、舱盖、充电、告警等级、日志类型、指令等全部使用枚举，杜绝魔法字符串。
- **数据与文案分离**：界面文案集中在 `TextId` + `AppStrings`，历史日志也按下发数据实时渲染。
- **语义化主题**：界面只使用 `ColorScheme` 语义色（surface / textPrimary / accent 等），深浅色一键切换。
- **统一尺寸**：间距、圆角、字号、控件高度集中在 `Dimens`，避免散落的魔法数字。
- **复用组件**：按钮、输入框、状态标签、指标磁贴、设置行、空状态、Toast 等全部组件化。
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

## 六、构建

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

## 七、说明

- 地图优先使用高德 SDK；未配置 Key 时自动回退内置示意地图，标记按经纬度归一化排布。
- 应用启动时默认跟随系统深浅色；在“我的”中可手动选择主题，也可重新打开“跟随系统”。
- 新增 / 删除机巢、删除告警需要管理员角色；普通用户仍可查看与执行远程控制。