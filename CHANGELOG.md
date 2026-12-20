# Changelog

本项目遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/) 规范记录版本变更。

## [Unreleased]

- 待规划的 v1.1 / v1.2 迭代能力（详见 [docs/ROADMAP.md](docs/ROADMAP.md)）。

## [1.0.0] - 2026-12-04

### Added

- 建立独立项目仓库与工程管理文档（`README.md`、`AGENTS.md`、`CHANGELOG.md`、`docs/ROADMAP.md`）。
- 发现页浏览：支持主站（`www.iwara.tv`）与 AI 站（`www.iwara.ai`）切换、5 种排序与全年龄 / R18 分级筛选。
- 搜索与词典：内置中英日标签词典（`assets/data/tags_zh_en.json`）并支持社区词典 CDN 同步、搜索历史记录、命中词典标签一键切换及本地屏蔽过滤。
- 播放与下载：支持 `X-Version` 多清晰度视频源解析、手势控制播放器与支持 HTTP Range 断点续传、过期直链刷新的下载队列管理器。
- 移动端原生网络栈：接入 `native_dio_adapter`（Android 内嵌 Cronet / iOS NSURLSession），配合交互式 `BrowserVerifyPage` 同步真实浏览器 UA 与跨子域会话 Cookie。
- 自动化测试体系：覆盖 `XVersionSigner`、Cookie/UA 同步、搜索接口与控制器状态机、断点续传下载、标签词典/屏蔽规则及应用冒烟测试（19 项测试）。

### Fixed

- 修复关键词搜索触发 `500 errors.serverError` 的问题：将 `/search` 请求的 `type` 从 `video` 修正为 `videos`，拆出搜索专用排序枚举 `SearchSort`（`relevance` / `date` / `likes` / `views`），并在服务端查询串正确拼接标签与分级过滤条件。
- 修复搜索与详情加载异常提示展示原始 `IwaraApiException(...)` 字符串的问题，映射本地化错误提示并调整非 Cloudflare 错误卡片按钮优先级。
