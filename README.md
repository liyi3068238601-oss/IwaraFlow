<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/brand/iwaraflow_icon_dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/brand/iwaraflow_icon.svg">
    <img src="assets/brand/iwaraflow_icon.svg" alt="IwaraFlow 绯樱连字图标" width="96" height="96">
  </picture>
</p>

<h1 align="center">IwaraFlow</h1>

<p align="center">
  <strong>一款自用、更适人的 I 站客户端</strong><br>
  用中文搜标签，单手刷视频，过几天还找得到那条没记住标题的作品。
</p>

<p align="center">
  <a href="https://github.com/sakiko0901/IwaraFlow/releases/latest"><img src="https://img.shields.io/github/v/release/sakiko0901/IwaraFlow?label=Release&amp;color=F25C8A&amp;style=flat-square" alt="最新 Release"></a>
  <a href="#下载安装"><img src="https://img.shields.io/badge/Android-7.0%2B-64748B?style=flat-square" alt="Android 7.0+"></a>
  <a href="pubspec.yaml"><img src="https://img.shields.io/badge/Flutter-64748B?style=flat-square&amp;logo=flutter&amp;logoColor=white" alt="Flutter"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/sakiko0901/IwaraFlow?color=64748B&amp;style=flat-square" alt="MIT License"></a>
  <a href="https://github.com/sakiko0901/IwaraFlow/actions/workflows/release.yml"><img src="https://img.shields.io/badge/Actions-Android%20release-64748B?style=flat-square" alt="Android 发布工作流"></a>
</p>

<p align="center">
  <a href="https://github.com/sakiko0901/IwaraFlow/releases/latest"><strong>下载 Android 最新版</strong></a> ·
  <a href="#体验亮点">体验亮点</a> ·
  <a href="#手势速查">手势速查</a> ·
  <a href="CHANGELOG.md">更新日志</a> ·
  <a href="docs/ROADMAP.md">迭代路线</a> ·
  <a href="LICENSE">MIT License</a>
</p>

## 网页端逛 I 站 vs IwaraFlow

最初写 IwaraFlow，只是想让自己在手机上逛 I 站舒服点。常用的操作放在大拇指够得着的地方，平时用不到的控件就收起来。自己用顺手了，也就顺便开源了。

| 用手机逛网页版时，我常碰到的事 | 在 IwaraFlow 里 |
| --- | --- |
| 知道中文叫法，猜不准英文标签 | 输入中文选标签，再按年月缩小范围 |
| 想找上周看过的视频，忘了标题 | 在观看历史里一起搜 UP 主和日期 |
| 竖屏看视频，进度条总是点不准 | 在画面上横滑预览进度，滑过头了还能上滑取消 |
| 推荐里反复刷到不想看的 UP 主 | 长按关注按钮，就能在本地屏蔽 |
| 看完图集，想回条评论、再看看作者的新作 | 在图集下回复，点头像看作品，关注后从首页追更 |
| 遇到验证，要来回切换页面 | 在应用内完成验证，返回时同步会话 |

## 体验亮点

<table>
  <tr>
    <td width="50%" valign="top">
      <strong>刷视频，也逛图集</strong><br><br>
      主站和 AI 站随时切换。下拉换一批推荐，也能按分区逛，或翻翻日榜、周榜、月榜、年榜和总榜。图集可以逐张翻，点开原图放大看。
    </td>
    <td width="50%" valign="top">
      <strong>想看的搜得到，不想看的能藏起来</strong><br><br>
      内置 3,038 个中英日标签，支持在线同步词典。多个标签取交集，还能选年份、月份或日期范围。关键词、标签和 UP 主都能加入本地屏蔽规则。
    </td>
  </tr>
  <tr>
    <td valign="top">
      <strong>按熟悉的 B 站手势看视频</strong><br><br>
      竖屏收起多余控件，画质和倍速随手可调。视频支持排队下载、断点续传和离线播放，下载直链过期会自动尝试刷新。简介、图集说明和评论里的网址可以直接点开。
    </td>
    <td valign="top">
      <strong>从观看历史里找回旧视频</strong><br><br>
      按今天、昨天、近 7 天和更早的月份分组。用空格隔开多个关键词，可以组合搜索标题、UP 主、用户名、视频 ID、站点和观看日期。
    </td>
  </tr>
  <tr>
    <td valign="top">
      <strong>关注作者，接着聊</strong><br><br>
      未登录也能看本地关注的动态。用密码或内置网页登录后，可以同步关注、给视频点赞，在视频和图集下回复评论，也能编辑或删除自己的留言。
    </td>
    <td valign="top">
      <strong>有新版时才打扰你</strong><br><br>
      Android 内嵌 Cronet，无需 Google Play 服务。可自定义 API 镜像。启动时静默检查 GitHub Releases，只有发现未忽略的新版才提示。可以立即下载、稍后再说，或忽略这个版本。
    </td>
  </tr>
</table>

> [!TIP]
> 在视频详情页或 UP 主主页，**长按「关注」或「已关注」** 就能屏蔽这位 UP 主。想再看到对方的作品，在同一处长按即可解除屏蔽。

## 手势速查

| 在播放画面上 | 操作效果 |
| --- | --- |
| **双击** | 播放或暂停 |
| **播放时长按**，再左右滑 | 长按 `2.0x`，左滑 `1.5x`，右滑 `3.0x`，松手恢复原速 |
| **左右滑动** | 预览目标时间，松手跳转。想取消就先上滑再松手 |
| **左半边 / 右半边** 上下滑 | 左侧调亮度，右侧调音量 |
| **全屏时双指捏合或张开** | 缩小或放大画面 |

## 下载安装

> [!TIP]
> 在 [最新 Release](https://github.com/sakiko0901/IwaraFlow/releases/latest) 的 **Assets** 里下载 `IwaraFlow-vX.Y.Z-android.apk`。<br>
> **Android 7.0+**（`minSdk 24`）通用包，支持 ARM64、ARMv7 和 x86_64，无需按机型挑包。

> [!IMPORTANT]
> **从 v1.0.0 升级前请留意签名。** 初版使用本机 Debug 签名。如果新版改用不同密钥，需要先卸载旧版再安装，卸载会清除应用本地数据。签名相同的后续版本可直接覆盖升级。

### 验证与代理

> [!NOTE]
> 遇到 **Cloudflare 验证** 时，点错误卡片上的验证按钮，在内置浏览器完成验证后返回。应用会读取浏览器实际使用的 User-Agent，并把 Cookie 同步到站点和相关子域名。
>
> **HTTP 代理** 留空时，Iwara API 默认使用系统原生网络栈（Android 用 Cronet，iOS 用 NSURLSession），更新请求直连。设置代理后，API 优先走代理，连接失败时可回退直连。GitHub 更新检查和 APK 下载只走所设代理。

## 开发与维护

<details>
<summary><strong>项目结构与本地构建</strong></summary>

开发前请先看 [AGENTS.md](AGENTS.md)，其中记录了搜索参数、浏览器验证、视频直链签名等约定。

```text
iwara_flow/
├── lib/
│   ├── core/          # 常量、主题、设置、SQLite、网络客户端与 X-Version 签名
│   ├── data/          # 数据模型、账号、词典、屏蔽、片库、下载与更新服务
│   └── features/      # 发现、搜索、榜单、图集、播放、历史、设置与侧栏
├── assets/
│   ├── brand/         # 绯樱连字 if 图标和深色变体
│   └── data/          # 中英日标签词典与授权说明
├── test/              # 单元测试与组件测试
└── docs/              # 迭代路线图
```

在项目根目录执行以下命令。两种 Android 构建都要保留 Cronet 参数，以便在没有 Google Play 服务的设备上使用。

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
<summary><strong>维护者指南 · 签名、发版与应用内更新</strong></summary>

客户端启动时查询 [GitHub 最新发布接口](https://api.github.com/repos/sakiko0901/IwaraFlow/releases/latest)。发布前，同步更新 [pubspec.yaml](pubspec.yaml) 和 [版本常量](lib/core/constants/iwara_constants.dart) 中的版本号与构建号，更新 [变更日志](CHANGELOG.md)，再提交并推送到 `main`。

### 固定签名

本地可使用 `android/key.properties`（已被 Git 忽略）或环境变量。CI 在 GitHub Actions Secrets 中配置下表最后一列。

| 本地属性 | 本地环境变量 | Actions Secret |
| --- | --- | --- |
| `storeFile` | `ANDROID_KEYSTORE_PATH` | `ANDROID_KEYSTORE_BASE64`（密钥库文件的 Base64 内容） |
| `storePassword` | `ANDROID_KEYSTORE_PASSWORD` | `ANDROID_KEYSTORE_PASSWORD` |
| `keyAlias` | `ANDROID_KEY_ALIAS` | `ANDROID_KEY_ALIAS` |
| `keyPassword` | `ANDROID_KEY_PASSWORD` | `ANDROID_KEY_PASSWORD` |

未指定密钥库时，Release 构建会回退到 Debug 签名。要让用户能覆盖升级，请在本地和 CI 使用同一把固定密钥，切勿提交密钥库或密码。

### 方式一 · 推送标签触发 GitHub Actions

在准备发布的提交上执行，以下以 `v1.0.1` 为例。

```powershell
git tag v1.0.1
git push origin v1.0.1
```

[发布工作流](.github/workflows/release.yml) 会先检查同名 Release 是否存在。若已存在则跳过，否则执行静态检查与测试，用标签版本号和 `GITHUB_RUN_NUMBER` 构建通用 APK，生成 `SHA256SUMS.txt`，并发布为最新 Release。

也可从 [Actions](https://github.com/sakiko0901/IwaraFlow/actions/workflows/release.yml) 手动触发。留空 `tag` 时优先使用所选标签，在分支上则读取 `pubspec.yaml`。手动触发不会跳过已有 Release。

### 方式二 · 本地构建并用 GitHub CLI 发布

确认本地代码与远端 `main` 一致，版本号与下方标签匹配。逐步执行，检查和构建全部成功后再发布，无需另行推送标签。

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

### 声明与致谢

IwaraFlow 是我为自用开发的非官方第三方客户端，与 Iwara 官方无关。项目不托管或分发站内视频和图片。

账号令牌、观看历史、本地收藏夹和屏蔽规则只保存在你的设备上。应用不保存登录密码，检查 GitHub 更新时也不会携带 Iwara 登录凭证。

项目代码以 [MIT License](LICENSE) 开源。感谢 **LoveIwara** 提供多语言标签词典，详见 [词典授权说明](assets/data/LoveIwara-LICENSE.txt)。
