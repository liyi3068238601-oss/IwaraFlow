<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/brand/iwaraflow_icon_dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/brand/iwaraflow_icon.svg">
    <img src="assets/brand/iwaraflow_icon.svg" alt="IwaraFlow" width="96" height="96">
  </picture>
</p>

<h1 align="center">IwaraFlow</h1>

<p align="center">
  <strong>现代跨平台 Iwara 客户端</strong><br>
  专为移动端重构浏览、检索、播放与片库管理体验。
</p>

<p align="center">
  <a href="https://github.com/sakiko0901/IwaraFlow/releases/latest"><img src="https://img.shields.io/github/v/release/sakiko0901/IwaraFlow?label=Release&amp;color=F25C8A&amp;style=flat-square" alt="Latest Release"></a>
  <a href="#下载安装"><img src="https://img.shields.io/badge/Android-7.0%2B-64748B?style=flat-square" alt="Android 7.0+"></a>
  <a href="pubspec.yaml"><img src="https://img.shields.io/badge/Flutter-3.11%2B-64748B?style=flat-square&amp;logo=flutter&amp;logoColor=white" alt="Flutter"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/sakiko0901/IwaraFlow?color=64748B&amp;style=flat-square" alt="MIT License"></a>
  <a href="https://github.com/sakiko0901/IwaraFlow/actions/workflows/release.yml"><img src="https://img.shields.io/badge/CI-Android%20release-64748B?style=flat-square" alt="Android Release Workflow"></a>
</p>

<p align="center">
  <a href="https://github.com/sakiko0901/IwaraFlow/releases/latest"><strong>下载最新版</strong></a> ·
  <a href="#核心界面">核心界面</a> ·
  <a href="#核心特性">核心特性</a> ·
  <a href="#交互手势">交互手势</a> ·
  <a href="#架构与自动更新">架构与更新</a> ·
  <a href="#开发与维护">开发指南</a>
</p>

---

## 核心界面

<p align="center">
  <img src="docs/images/showcase-overview.png" alt="IwaraFlow 核心界面一览" width="100%">
</p>

<p align="center">
  <sub>发现页双列内容流、多语言标签检索与筛选、时间线观看历史（界面结构示意图）</sub>
</p>

## 核心特性

<table>
  <tr>
    <td width="50%" valign="top">
      <strong>内容浏览与全链路图集</strong><br><br>
      支持主站（<code>www.iwara.tv</code>）与 AI 站（<code>www.iwara.ai</code>）切换；提供推荐、关注、热门、最新、高赞、播放量与人气排序，视频与图片各自内置 9 大可折叠分区及日 / 周 / 月 / 年 / 总榜。图集支持多图详情、相关推荐与原图缩放查看。
    </td>
    <td width="50%" valign="top">
      <strong>多语言标签检索与本地屏蔽</strong><br><br>
      内置 3,038 条中英日标签词典并支持社区 CDN 同步，输入中文即可映射精确英文标签；支持多标签交集（AND）、年份与自定义时间区间检索，已选标签内嵌于搜索栏胶囊内。本地 SQLite 屏蔽规则支持按关键词、标签及作者实时过滤。
    </td>
  </tr>
  <tr>
    <td valign="top">
      <strong>移动端播放与离线下载</strong><br><br>
      通过 <code>X-Version</code> 动态签名解析 <code>Source / 720 / 540 / 360</code> 多档视频源，兼容全区域手势控制与本地离线播放。下载器基于 HTTP Range <code>.part</code> 实现并发队列与断点续传，签名直链过期时自动刷新恢复。
    </td>
    <td valign="top">
      <strong>时间线片库与账号互动</strong><br><br>
      观看历史按今天、昨天、近 7 天及历史月份时间轴分组，支持空格分隔多关键词组合检索（标题、作者、用户名、视频 ID、站点及日期）并高亮命中。登录后支持云端关注同步、资料编辑、点赞以及视频 / 图集楼中楼评论管理。
    </td>
  </tr>
  <tr>
    <td valign="top">
      <strong>原生网络栈与会话同步</strong><br><br>
      Android 默认内嵌 Cronet（无需 Google Play 服务），iOS 使用 NSURLSession；内置浏览器验证页回读真实系统 <code>User-Agent</code> 并跨子域同步 Cookie。支持自定义 API 镜像地址与 HTTP 代理配置。
    </td>
    <td valign="top">
      <strong>静默检查与自主更新</strong><br><br>
      集成 GitHub Releases 更新模块，启动时静默查询最新版本。已是最新版、无可用发布包或处于离线状态时不弹出任何提示；检测到新版本时由用户自主选择下载并校验安装、暂不更新或忽略该版本。
    </td>
  </tr>
</table>

## 交互手势

<p align="center">
  <img src="docs/images/player-gestures.png" alt="播放器手势与详情交互图解" width="100%">
</p>

> [!TIP]
> 在视频详情页或创作者主页中，**长按「关注 / 已关注」按钮**可直接弹出屏蔽或解除屏蔽确认窗口；视频简介、图集说明、创作者简介及评论正文内的 `http(s)://` 与 `www.` 链接均支持自动识别并跳转外部浏览器或对应应用。

## 架构与自动更新

<p align="center">
  <img src="docs/images/architecture-sync.png" alt="网络架构、本地隐私与自动更新流程" width="100%">
</p>

- **凭据隔离**：登录密码不落盘；`Authorization` Bearer 令牌仅附加至目标 Iwara API 域名，视频直链与 GitHub 更新请求均独立发送，不携带账户会话凭据。
- **验证与代理**：遇 Cloudflare 安全检查时，在应用内完成验证后自动同步真实 `User-Agent` 与跨子域 Cookie。未配置 HTTP 代理时，API 使用系统原生网络栈且更新请求直连；配置代理后，API 与 GitHub 更新下载均按所设代理路由。

## 下载安装

> [!TIP]
> 前往 [最新 Release](https://github.com/sakiko0901/IwaraFlow/releases/latest) 的 **Assets** 区域下载 `IwaraFlow-vX.Y.Z-android.apk`。<br>
> 通用包支持 **Android 7.0+**（`minSdk 24`），包含 ARM64、ARMv7 与 x86_64 架构。

> [!IMPORTANT]
> **签名兼容性提示**：`v1.0.0` 初始版本使用本机 Debug 密钥签名。后续切换为固定正式签名密钥时，首次迁移需先卸载旧版（会清除应用本地数据），此后使用同一密钥构建的版本均可直接覆盖升级。

## 开发与维护

<details>
<summary><strong>项目结构与本地构建</strong></summary>

参与开发前请参阅 [AGENTS.md](AGENTS.md)，其中定义了 `/search` 参数契约、异常捕获顺序、浏览器验证与视频签名等核心不变量。

```text
iwara_flow/
├── lib/
│   ├── core/          # 常量、主题、设置存储、SQLite、网络客户端与 X-Version 签名
│   ├── data/          # 数据模型、账号、词典、屏蔽规则、片库、下载与更新服务
│   └── features/      # 发现、搜索、榜单、图集、播放详情、历史时间线、更新与设置
├── assets/
│   ├── brand/         # 绯樱连字 if 矢量图标母稿（浅色 / 深色）
│   └── data/          # 内置中英日标签词典与第三方授权文件
├── test/              # 单元测试与组件测试
└── docs/              # 迭代路线图与文档配图
```

在项目根目录执行以下命令（Android 构建需保留 `--dart-define=cronetHttpNoPlay=true` 以启用内嵌 Cronet 引擎）：

```powershell
flutter pub get
flutter analyze
flutter test -r expanded

# 调试包
flutter build apk --debug --dart-define=cronetHttpNoPlay=true

# 通用发布包
flutter build apk --release --dart-define=cronetHttpNoPlay=true
```

</details>

<details>
<summary><strong>维护者指南 · 签名、发版与更新推送</strong></summary>

客户端启动时查询 [GitHub Latest Release API](https://api.github.com/repos/sakiko0901/IwaraFlow/releases/latest)。发版前请同步更新 [pubspec.yaml](pubspec.yaml) 与 [版本常量](lib/core/constants/iwara_constants.dart) 中的版本号和构建号，更新 [CHANGELOG.md](CHANGELOG.md)，然后提交并推送至 `main`。

### 固定签名配置

本地支持 `android/key.properties`（已被 `.gitignore` 忽略）或环境变量；CI 请在 GitHub Actions Secrets 中配置对应字段。未提供密钥库时将回退至 Debug 签名，请勿将密钥文件或密码提交至仓库。

| 本地属性 | 本地环境变量 | Actions Secret |
| --- | --- | --- |
| `storeFile` | `ANDROID_KEYSTORE_PATH` | `ANDROID_KEYSTORE_BASE64`（密钥库 Base64 编码） |
| `storePassword` | `ANDROID_KEYSTORE_PASSWORD` | `ANDROID_KEYSTORE_PASSWORD` |
| `keyAlias` | `ANDROID_KEY_ALIAS` | `ANDROID_KEY_ALIAS` |
| `keyPassword` | `ANDROID_KEY_PASSWORD` | `ANDROID_KEY_PASSWORD` |

### 方式一 · 推送标签触发 GitHub Actions

```powershell
git tag v1.0.1
git push origin v1.0.1
```

[发布工作流](.github/workflows/release.yml) 会先校验同名 Release 是否存在（若已存在则跳过以避免覆盖手动签名包），否则执行静态检查、测试、通用 APK 构建与 `SHA256SUMS.txt` 生成，并发布为最新 Release。也可在 [Actions](https://github.com/sakiko0901/IwaraFlow/actions/workflows/release.yml) 中通过 `workflow_dispatch` 手动触发。

### 方式二 · 本地构建并手动发布

确认本地代码已与远端 `main` 同步，验证通过后执行：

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

</details>

---

## 开源协议与声明

- IwaraFlow 为独立的开源第三方客户端，与 Iwara 官方无任何隶属关系，不托管也不分发任何音视频或图片资源。
- 账号令牌、观看历史、本地收藏夹与屏蔽规则均仅存储在设备本地，不经过任何第三方中转服务器。
- 项目源码基于 [MIT License](LICENSE) 开源；内置多语言标签词典源自 **LoveIwara**，授权信息请参阅 [词典授权说明](assets/data/LoveIwara-LICENSE.txt)。
