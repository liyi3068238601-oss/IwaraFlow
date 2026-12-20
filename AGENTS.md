# AGENTS.md

本文件面向后续参与 `IwaraFlow` 开发、维护与升级迭代的开发者和 AI Agent，约定项目架构、关键接口不变量及工程交付规范。

## 技术栈与架构分层

- **框架与状态管理**：Flutter (`sdk: ^3.11.5`) + `Provider` / `ChangeNotifier`。
- **目录职责**：
  - `lib/core/constants/iwara_constants.dart`：站点枚举（`IwaraSite`）、列表排序（`VideoSort`）、搜索排序（`SearchSort`）、内容分级（`ContentRating`）与基础域名/默认盐值常量。
  - `lib/core/network/`：`IwaraApiClient`（Dio + `CookieManager` + `NativeAdapter`）、`XVersionSigner`、异常类（`IwaraApiException`、`CloudflareChallengeException`）。
  - `lib/core/storage/`：`SettingsStore`（`SharedPreferences`）与 `AppDatabase`（`sqflite`：下载任务、屏蔽规则、搜索历史）。
  - `lib/data/`：数据模型与纯业务服务（`TagDictionaryService`、`BlocklistService`、`DownloadManager`）。
  - `lib/features/`：按业务域划分页面与控制器（`discover`、`search`、`player`、`downloads`、`settings`、`shell`、`shared`）。

## 必须遵守的关键不变量

改动网络层、搜索、播放器或验证页前，请务必确认不破坏以下已踩坑验证过的约束：

1. **`/search` 接口参数契约**
   - `type` 必须传复数 **`videos`**（不可传单数 `video`，否则上游返回 `500 errors.serverError`）。
   - `sort` 必须使用 `SearchSort`（`relevance` / `date` / `likes` / `views`），不可传 `/videos` 列表专用的 `VideoSort`（`trending` / `popularity`）。
2. **`/search` 查询串拼接顺序（`IwaraApiClient.buildSearchQuery`）**
   - 自由文本关键词**必须**位于 `{...}` 过滤块之前，否则上游会静默丢弃自由文本。
   - 多标签交集（AND）使用独立的 `{tags:[tag1]} {tags:[tag2]}` 块（单个括号内逗号在 Iwara 语法中为 OR）；分级使用 `{rating=general}` / `{rating=ecchi}`。
3. **异常捕获顺序**
   - `CloudflareChallengeException` 继承自 `IwaraApiException`。在所有 `try / catch` 中，**必须**将 `on CloudflareChallengeException` 放在 `on IwaraApiException` 之前，否则安全检查错误会被吞并成普通错误。
4. **移动端 HTTP 协议栈与打包参数**
   - `IwaraApiClient._configureHttpAdapter` 在未配置手动 HTTP 代理的 Android / iOS 环境下默认启用 `NativeAdapter`（`native_dio_adapter`），以匹配系统 Chromium / NSURLSession TLS 指纹。
   - Android 打包需附带 `--dart-define=cronetHttpNoPlay=true`，确保无 Google Play 服务的设备仍能内嵌运行 Cronet 引擎。
5. **浏览器验证与跨子域 Cookie 同步**
   - `BrowserVerifyPage` 不得写死覆盖 WebView `User-Agent`，需回读真实 `navigator.userAgent`。
   - `IwaraApiClient.saveExternalCookies` 需无论 Cookie 数量是否为空都同步更新 UA，并将同步到的 Cookie 规范化 `path = '/'`，写入 `apiq.iwara.tv`、站点主域名、`i.iwara.tv` 与 `files.iwara.tv`。
6. **视频直链签名**
   - `fetchVideoSources` 必须通过 `XVersionSigner.calculate` 生成 `X-Version` 请求头，并读取 `SettingsStore.xVersionSalt` 支持运行期热更新盐值。

## 研发与协作规范

- **分支与工作区**：非微调需求建议基于 `main` 新建功能分支（如 `feat/xxx`、`fix/xxx`）或在独立 worktree 中开发。
- **提交规范**：遵循 Conventional Commits（`feat:`、`fix:`、`refactor:`、`test:`、`docs:`、`chore:`）。
- **质量门禁**：每次提交或交付前，必须在项目根目录执行以下检查并确保全部通过：
  ```bash
  flutter analyze
  flutter test -r expanded
  ```
- **文档同步**：任何用户可见的功能增减、接口变更或重大修复，同步更新 `CHANGELOG.md` 并在必要时更新 `docs/ROADMAP.md`。
