# IwaraFlow

面向移动端的跨平台 Flutter Iwara 客户端，聚焦稳定的网络连通、精准的标签检索、手势播放体验与本地离线下载管理。

## 核心能力

- **发现浏览**：支持主站（`www.iwara.tv`）与 AI 站（`www.iwara.ai`）切换，提供热门 / 最新 / 高赞 / 播放量 / 人气排序与全年龄 / R18 分级筛选。
- **关键词搜索与中英日标签词典**：内置中英日标签词典并支持从社区 CDN 同步扩充；支持关键词搜索（相关度 / 最新 / 高赞 / 播放量）、自动匹配精确标签一键切换、以及标签组合浏览。
- **本地屏蔽规则**：支持按关键词、标签、作者实时过滤发现与搜索结果，规则持久化存储在本地 SQLite 数据库中。
- **视频详情与手势播放**：通过 `X-Version` 签名解析多档清晰度视频流（`Source` / `720` / `540` / `360`），内置手势播放器支持倍速、音量/亮度调节与本地离线视频播放。
- **断点续传下载**：基于 `DownloadManager` 实现 HTTP Range `.part` 断点续传、并发队列控制与过期签名直链自动刷新。
- **网络栈与会话同步**：移动端默认使用 `native_dio_adapter`（Android 内嵌 Cronet / iOS NSURLSession），配合内置可见浏览器验证页（`BrowserVerifyPage`）同步真实系统 UA 与跨子域 Cookie；同时支持自定义 API 镜像地址与 HTTP 代理配置。

## 目录结构

```text
iwara_flow/
├── lib/
│   ├── core/          # 常量、主题、SQLite 存储、SettingsStore、网络客户端与 X-Version 签名
│   ├── data/          # 数据模型与业务服务（词典、屏蔽规则、下载管理器）
│   └── features/      # 页面与状态控制器（发现、搜索、播放详情、下载、设置、壳层导航）
├── assets/
│   └── data/          # 内置中英日精选标签词典 (tags_zh_en.json)
├── test/              # 单元测试与组件冒烟测试
└── docs/              # 迭代路线图与设计文档
```

## 快速开始

```bash
# 1. 安装依赖
flutter pub get

# 2. 静态检查与自动化测试
flutter analyze
flutter test -r expanded

# 3. 打包 Android Debug APK（内嵌 Cronet，不依赖 Google Play 服务）
flutter build apk --debug --dart-define=cronetHttpNoPlay=true

# 4. 打包分架构 Release APK
flutter build apk --release --split-per-abi --dart-define=cronetHttpNoPlay=true
```

## 项目管理文档

- 开发与架构约束：[AGENTS.md](AGENTS.md)
- 变更记录：[CHANGELOG.md](CHANGELOG.md)
- 迭代路线图：[docs/ROADMAP.md](docs/ROADMAP.md)
