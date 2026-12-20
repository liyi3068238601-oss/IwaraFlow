# IwaraFlow

面向移动端的跨平台 Flutter Iwara 客户端，聚焦稳定的网络连通、精准的标签检索、手势播放体验与本地离线下载管理。

[下载 Android 最新版](https://github.com/sakiko0901/IwaraFlow/releases/latest)

## 核心能力

- 视频与图片浏览、搜索和榜单，支持账号登录、评论与回复、本地收藏和关注。
- 观看历史按日和月份分组，可按标题、作者、视频 ID、站点和日期组合搜索。
- 启动时静默检查 GitHub Releases，设置页支持手动检查。Android 下载完成后由系统确认安装，可取消下载或忽略版本。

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

## 如何发布新版本并自动推送更新

准备 Flutter stable、JDK 17 和 Android SDK。先同步 pubspec.yaml 和 IwaraConstants 的版本，递增构建号，提交并推送 main。客户端启动时查询最新正式版，只有用户选择更新才会下载。

自动发布可执行 `git tag vX.Y.Z && git push origin vX.Y.Z`（替换实际版本，PowerShell 5.1 分两行执行）。Actions 检查代码、测试、构建通用 APK 并发布校验文件。也可在 Actions 手动指定版本标签，已有标签会按对应提交重建。在分支上留空时读取 pubspec.yaml 的版本。运行编号用作 versionCode，发布前确保高于上一版。

手动发布时在 PowerShell 执行以下命令，使用尚未推送的版本号，手动发布可能同时触发标签事件，流水线发现已有 Release 时会跳过，以保留手动上传的签名包。手动运行 Actions 则会重新发布，请先核对签名。

```powershell
flutter pub get
flutter analyze
flutter test -r expanded
flutter build apk --release --dart-define=cronetHttpNoPlay=true
$tag = 'v1.0.1'
$apk = "IwaraFlow-$tag-android.apk"
Copy-Item build/app/outputs/flutter-apk/app-release.apk $apk
"$((Get-FileHash $apk -Algorithm SHA256).Hash.ToLower())  $apk" | Set-Content SHA256SUMS.txt -Encoding ascii
gh release create $tag $apk SHA256SUMS.txt --target main --generate-notes --latest
```

覆盖安装需要沿用同一签名。配置 android/key.properties 的 storeFile（绝对路径或相对 android 的路径）、storePassword、keyAlias、keyPassword，或设置 ANDROID_KEYSTORE_PATH、ANDROID_KEYSTORE_PASSWORD、ANDROID_KEY_ALIAS、ANDROID_KEY_PASSWORD。CI 将路径变量替换成 ANDROID_KEYSTORE_BASE64，四项均存入 Actions Secrets。缺失密钥时使用调试签名，临时 runner 的签名可能每次不同，无法覆盖升级。请勿提交密钥。

项目代码采用 MIT 许可证。第三方词典授权见 assets/data/LoveIwara-LICENSE.txt。
