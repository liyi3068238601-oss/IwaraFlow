<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/brand/iwaraflow_icon_dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/brand/iwaraflow_icon.svg">
    <img alt="IwaraFlow" src="assets/brand/iwaraflow_icon.svg" width="92" />
  </picture>
</p>

<h1 align="center">IwaraFlow</h1>

<p align="center">
  <strong>一款自用打磨、更适人的跨平台 Iwara 客户端</strong><br/>
  顺手、干净、少折腾，把手机屏幕真正还给视频与图片本身。
</p>

<p align="center">
  <a href="https://github.com/sakiko0901/IwaraFlow/releases/latest"><strong>下载 Android 最新版</strong></a>
  ·
  <a href="CHANGELOG.md">更新日志</a>
  ·
  <a href="docs/ROADMAP.md">迭代路线</a>
  ·
  <a href="LICENSE">MIT License</a>
</p>

---

## 为什么做它

手机浏览器逛 I 站实在不算舒服：筛选条件挤成一团、搜索中文标签要靠猜、找回前几天看过的视频全靠记忆、播放器手势生硬、遇到验证还经常断线。

IwaraFlow 最初只是为了**自己刷 I 站更舒服**而写的第三方 Flutter 客户端。整体交互参考了大家最熟悉的 B 站移动端习惯——能藏的冗余控件都收起来，常用操作放到大拇指顺手的位置，看图、搜标签、翻历史、发评论、下视频都在一个安静清爽的界面里完成。写完觉得挺顺手，就顺便开源放出来了。

## 更适人的体验

### 刷得顺手（视频 & 图片全链路）
- **主站 / AI 站一键切换**：无缝切换 `www.iwara.tv` 与 `www.iwara.ai`。
- **双列瀑布流发现页**：去掉多余外露标签，下拉直接换批推荐；登录后同步订阅动态，未登录也能聚合本地关注的 UP 主并在首页提示更新。
- **分区与榜单补全**：侧边栏内置视频与图片各 9 大可折叠分区；排行榜覆盖 **日榜 / 周榜 / 月榜 / 年榜 / 总榜**，支持视频与图片双榜切换。
- **图集浏览**：支持多图详情、相关推荐、图集评论以及全屏高清 / 原图缩放查看。

### 搜得到，也挡得住
- **3,000+ 中英日标签词典**：内置精选词典并支持从社区 CDN 同步扩充，输入中文即可命中对应的英文标签，也能组合多标签（AND 交集）检索。
- **年份与区间筛选**：按年份、年月或自定义时间段精确回溯老作品。
- **更干净的结果页**：已选标签内嵌在搜索胶囊里，不再多占一行；上滑浏览时排序栏会自动收起，明显下滑或回到顶部才滑出。
- **本地屏蔽规则**：支持按关键词、标签、UP 主实时过滤发现与搜索结果（持久化于本地 SQLite）。在 UP 主主页或详情页**长按关注按钮**，就能快速屏蔽或解除屏蔽。

### 看得舒服（类 B 站手势播放 & 详情）
- **多清晰度解析**：通过 `X-Version` 签名解析 `Source / 720 / 540 / 360` 视频流，支持离线缓存视频本地播放。
- **顺手播放器手势**：竖屏采用精简控制栏，支持任意区域双击播放/暂停、长按倍速并左右滑切换 `1.5x / 2.0x / 3.0x`、滑进度可上滑取消、左侧调亮度 / 右侧调音量、全屏双指捏合缩放。
- **更自然的详情与外链**：视频标题行内标识分级、标签紧凑清爽；视频简介、图集说明、UP 主简介与评论正文中的 `http(s)://` / `www.` 链接自动识别，点击即可在外部浏览器或对应应用打开。
- **断点续传下载**：支持 HTTP Range `.part` 断点续传、并发队列控制，以及签名直链过期自动刷新。

### 记得住，也能互动
- **历史记录时间线与搜索**：按 **今天 / 昨天 / 近 7 天 / 月份** 自动分组展示观看时间点，支持按标题、UP 主、用户名、视频 ID、站点和日期多关键词实时搜索并高亮命中。
- **账号与资料同步**：支持账号密码或内置网页登录（只保存令牌，密码不落盘），可在侧边栏直接编辑昵称简介、前往官网页同步头像，并自动汇总云端关注。
- **站内互动**：视频与图集评论区支持浏览楼中楼预览、发表评论、回复、编辑与删除自己的评论；视频详情页登录后支持直接点赞 / 取消点赞。

### 连得稳，不打扰
- **原生网络栈**：Android 默认内嵌 Cronet（无需依赖 Google Play 服务），iOS 使用 NSURLSession；支持自定义 API 镜像地址与 HTTP 代理。
- **会话与验证同步**：内置可见浏览器验证页，通过后自动回读真实系统 UA 并跨子域同步 Cookie。
- **无打扰更新检查**：每次打开 App 静默查询 GitHub Releases。**已是最新版本、没有新包或网络离线时不会弹出任何提示**；只有发现新版本时才弹窗，由你自己决定「下载并更新」「暂不更新」「忽略此版本」或「前往 GitHub」。

---

## 下载与使用小贴士

- **Android 安装包**：前往 [Releases 最新版](https://github.com/sakiko0901/IwaraFlow/releases/latest) 下载 `IwaraFlow-vX.Y.Z-android.apk`（通用包支持 ARM64 / ARMv7 / x86_64，需 Android 7.0+ / `minSdk 24`）。
- **遇到 Cloudflare 验证**：点击错误卡片上的验证按钮，在内置页面完成一次验证后返回，Cookie 与真实 UA 会自动同步。
- **快捷屏蔽 UP 主**：无需跳转设置，在视频详情页或 UP 主主页**长按关注按钮**即可弹窗屏蔽或取消屏蔽。
- **代理说明**：如配置了 HTTP 代理，App 会自动将其应用到 API 请求以及 GitHub 更新检查与 APK 下载；未配置时直连并使用系统原生网络栈。
- **关于签名与覆盖升级**：当前 `v1.0.0` 初始包使用本机 Debug 签名构建。后续若切换为固定正式密钥，请先卸载旧签名包一次，此后同密钥版本即可直接覆盖升级。

---

## 项目结构与自行构建

```text
iwara_flow/
├── lib/
│   ├── core/          # 常量、主题、SQLite 存储、SettingsStore、网络客户端与 X-Version 签名
│   ├── data/          # 数据模型与业务服务（账号、词典、屏蔽规则、片库、下载、更新）
│   └── features/      # 发现、搜索、榜单、图片、播放详情、历史时间线、更新弹窗、设置与侧栏
├── assets/
│   ├── brand/         # 绯樱连字 `if` 矢量品牌图标母稿
│   └── data/          # 内置中英日标签词典 (tags_zh_en.json) 及授权说明
├── test/              # 单元测试与组件测试
└── docs/              # 迭代路线图与设计文档
```

```bash
# 1. 安装依赖
flutter pub get

# 2. 静态检查与自动化测试
flutter analyze
flutter test -r expanded

# 3. 打包 Android Debug APK（内嵌 Cronet，不依赖 Google Play 服务）
flutter build apk --debug --dart-define=cronetHttpNoPlay=true

# 4. 打包通用 Release APK
flutter build apk --release --dart-define=cronetHttpNoPlay=true
```

开发与架构不变量约定见 [AGENTS.md](AGENTS.md)。

<details>
<summary><strong>发版与自动更新推送说明（维护者参考）</strong></summary>

客户端启动时查询 `https://api.github.com/repos/sakiko0901/IwaraFlow/releases/latest`，仅在存在未忽略的新版本时提示用户。

### 方式一：推送标签自动发版（GitHub Actions）

1. 同步更新 `pubspec.yaml` 与 `lib/core/constants/iwara_constants.dart` 中的版本号并提交推送至 `main`。
2. 推送形如 `vX.Y.Z` 的标签（PowerShell 5.1 请分两行执行）：

```powershell
git tag v1.0.1
git push origin v1.0.1
```

GitHub Actions（`.github/workflows/release.yml`）会自动运行 `flutter analyze` 与 `flutter test -r expanded`、构建通用 APK、生成 `SHA256SUMS.txt` 并发布为最新 Release。也可在 Actions 页面手动触发 `workflow_dispatch`（留空 tag 时读取 `pubspec.yaml` 版本）。

### 方式二：本地构建并手动发布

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

手动发布即使同时触发标签推送，流水线检测到对应 Release 已存在时也会自动跳过，避免覆盖本地签名包。

### 固定签名配置

覆盖安装要求前后版本使用同一签名。可在本地配置 `android/key.properties`（`storeFile`、`storePassword`、`keyAlias`、`keyPassword`，已加入 `.gitignore`）或对应环境变量（`ANDROID_KEYSTORE_PATH`、`ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD`）。CI 使用 GitHub Actions Secrets 中的 `ANDROID_KEYSTORE_BASE64` 与其余三项密码/别名变量。未配置密钥时会回退到 Debug 签名。请勿将密钥文件提交至仓库。

</details>

---

## 声明与开源协议

- IwaraFlow 为**个人自用为主的非官方第三方客户端**，与 Iwara 官方无任何关联，不托管也不分发任何音视频或图片内容。
- 账号令牌、屏蔽规则、收藏夹与观看历史均仅保存在你的设备本地，不经过任何第三方中转服务器；更新检查请求不会携带任何 Iwara 登录凭证。
- 项目代码基于 [MIT License](LICENSE) 开源；内置多语言标签词典源自 LoveIwara，授权协议见 [assets/data/LoveIwara-LICENSE.txt](assets/data/LoveIwara-LICENSE.txt)。
