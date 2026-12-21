# 剧无忧 — iOS 聚合影视 App

一个纯 SwiftUI + AVPlayer 的 iOS 视频聚合客户端，聚合采集站资源，覆盖**动漫 / 电影 / 电视剧 / 短剧 / AI漫剧**等频道。第三方平台需要 VIP 的内容，通过采集站提供的公开播放源直接播放，App 内不做会员限制。

## 视觉设计

- **App 名称**：剧无忧（图标：粉紫蓝渐变 + 白色播放键，全尺寸 AppIcon 已生成在 `Assets.xcassets/AppIcon.appiconset/`）
- **设计系统**：`Utils/Theme.swift` 统一配色（粉紫渐变品牌色）、圆角、玻璃拟态卡片、阴影
- **深色主题**：全局深色 + 玻璃拟态卡片 + 渐变高亮，Tab 栏粉色高亮
- **启动页**：`LaunchScreen.storyboard` 品牌渐变闪屏（App图标 + 剧无忧 +  slogan），配置在 `UILaunchStoryboardName`
- **状态组件**：`Views/StateViews.swift` 提供品牌加载动画（渐变旋转环+播放键脉冲）和空状态（浮动图标+重试按钮），已接入首页/分类/短剧/搜索各页
- **首页**：品牌头 + 短剧/漫剧渐变快捷卡片 + 分类 chips + 玻璃视频卡（评分角标）
- **详情页**：沉浸式封面头图 + 信息卡 + 渐变播放按钮 + 精致选集网格
- **搜索页**：大搜索框 + 热门搜索标签（自动换行 FlowLayout）+ 玻璃结果卡
- **源管理**：渐变测速卡 + 玻璃源卡片 + 状态徽章

## 目录结构

```
VIPVideo/
├── project.yml              # xcodegen 工程描述
├── build.sh                 # 一键生成并打开 Xcode 工程
├── README.md
└── VIPVideo/
    ├── VIPVideoApp.swift     # 入口
    ├── ContentView.swift     # Tab：推荐 / 分类 / 搜索 / 源管理
    ├── Models/
    │   ├── Video.swift       # 视频模型 + play_url 解析
    │   └── Source.swift      # 采集站源配置
    ├── Network/
    │   ├── APIClient.swift   # 苹果 CMS V10 接口封装
    │   └── SourceManager.swift
    ├── Views/
    │   ├── HomeView.swift
    │   ├── CategoryView.swift
    │   ├── SearchView.swift
    │   ├── DetailView.swift
    │   └── SourceManagerView.swift
    ├── Player/
    │   └── VideoPlayerView.swift
    └── Utils/Cache.swift
```

## 编译

需要 macOS + Xcode 15+。

```bash
brew install xcodegen
cd VIPVideo
chmod +x build.sh
./build.sh
```

Xcode 里选模拟器或真机，`Cmd+R` 运行。签名用你自己的 Apple ID 团队（在 `project.yml` 的 `DEVELOPMENT_TEAM` 填写）。

## 配置视频源（关键）

App 是聚合客户端，**本身不含片库，必须有一个采集站 API 才能出画面**——任何影视聚合 App 都不能凭空产生片源。

**已内置 5 个源（2026-12-21 本机实测），装好直接能看，无需自己接源：**

| 源 | 接口 | 实测 |
|---|---|---|
| 360资源 | `https://360zyzz.com/api.php/provide/vod/` | ✅ 51分类、带m3u8、1-2秒（主源） |
| 量子资源 | `https://lzzyapi.com/api.php/provide/vod/` | ✅ 40分类、带m3u8、1秒 |
| 巨量资源 | `https://api.juliang.live/api/provide/vod/` | ✅ 带m3u8、约0.6秒、7万+页 |
| 魔都资源 | `https://www.mdzyapi.com/api.php/provide/vod/` | ⚠️ 备用、响应约3秒、偶发超时 |
| 极速资源 | `https://www.jisuziyuan.com/api.php/provide/vod/` | ✅ 5995页、带m3u8、约5秒 |
| 金鹰资源 | `https://jyzy1.com/provide/vod/from/jinyingm3u8/at/json` | ✅ 6078页、带m3u8、约10秒（备用域名） |
| 暴风资源 | `https://bfzyapi.com/api.php/provide/vod/` | ⚠️ 默认关闭、本机连接被重置 |
| **低端影视** | `https://ddys.io` | ✅ 真实自建站、无广告、详情页直出 m3u8（专用适配器 `DDYSService`） |

**关于龙喵网影视导航**：该页列出的"在线视频"站里，多数是空壳/引流页（91毒舌、NO视频、DestinyTV、饭搭子等 5 个站返回完全相同的 1225B「永盛科技」跳转页；看片狂人/茶杯狐/威视TV+/搜片/稀饭影视连接超时或重置）。唯一核实有真实片源的是**低端影视**，已写成专用适配器接入——它不走苹果 CMS，而是自建站：列表 `/movie/page/N`、详情 `/movie/{slug}` 内 `switchSource(id,'m3u8','m3u8')` 直出 m3u8，适配器直接解析 HTML 提取播放地址。

启动时 App 会并发测活并自动切到最快的可用源；失效源会在「源管理」里标红。若内置源全部失效，再用下面方式自行添加：

### 方式一：批量导入（推荐）
底部「源管理」→「批量导入源」，每行一个，粘贴一次搞定：
```
源A,https://EXAMPLE1.COM/api.php
源B,https://EXAMPLE2.COM/api.php
https://EXAMPLE3.COM/api.php
```
点「导入并测速」，App 会并发测所有源的延迟、标记可用/失效，并自动切到最快的一个。

### 方式二：单个添加
「源管理」→「单个添加」，填名称和接口地址即可。

### 一键重测
「源管理」顶部「一键测速并选最快」，随时重新测活并自动切换。

接口要求：苹果 CMS V10 标准（见下方）。内置两个占位源默认关闭，替换为真实地址后即可用。

接口要求（苹果 CMS V10 标准）：
- 分类：`?ac=class` → `{"class":[{"type_id":"1","type_name":"电影"},...]}`
- 列表：`?ac=videolist&t=1&pg=1` → `{"list":[{vod_id, vod_name, vod_pic, vod_play_url, ...}], "pagecount":N}`
- 搜索：`?ac=videolist&wd=关键词&pg=1`
- 详情：`?ac=videolist&ids=视频ID`

采集中文站点的分类名通常是「电影 / 电视剧 / 动漫 / 综艺 / 短剧」，「分类」页按源站实际分类名显示，点哪个看哪个。

## 功能

- 首页推荐 + 分类筛选 + 关键词搜索
- **短剧/漫剧快捷入口**：首页顶部「短剧 / AI漫剧 / 动漫」三个渐变彩色卡片（短剧优先、带高光描边），点进专区自动聚合源站的短剧、AI漫剧、动漫各分类（红果同类内容），粉色主题、可切换分类、分页加载
- 底部 Tab 新增独立「短剧」标签页（在分类与搜索之间），全局主题色改为粉色
- 详情页：剧集列表、多线路切换、演员/简介/评分
- 播放器：m3u8 / mp4、暂停/继续、±10s、进度拖动、倍速 0.75x–2x、选集、全屏随系统旋转
- **去广告**：起播自动解析 m3u8，识别 `#EXT-X-DISCONTINUITY` 定位 TS 片头广告段并自动跳到正片；检测不到时显示「跳过片头」按钮手动跳；播放器菜单里有「自动去广告」开关。播放器只加载源站正片地址，不加载导航站的 JS/统计/iframe，广告劫持从根上进不来
- **玻璃拟态播放器面板**：顶部半透明标题栏（剧名+集数+更多菜单）、底部毛玻璃控制卡（渐变播放键、±10s、粉色进度条、选集芯片），"跳过片头"改为渐变胶囊按钮，点画面任意处显隐控制
- 多源热切换、启用/禁用、自定义添加、本地持久化
- 所有播放走采集站公开源，App 内无 VIP/会员/付费墙

## 说明

- 资源可用性取决于你填入的采集站；源失效时换一个即可。
- 播放地址由源站提供，App 只做解析和播放，不存储、不缓存任何影片内容。
- `NSAllowsArbitraryLoads` 已开启，以兼容 http 类型的采集接口。

