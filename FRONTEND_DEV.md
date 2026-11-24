# 前端 / 桌面端 / App 二开说明

> 2026-11-24 导入两份官方前端源码，均为官方 tarball 原版、独立 git 仓库。
> 这两份就是"改前端页面 + 做桌面端 + 做 App"的开源基础。

## 0. 先说清楚：11001 的源码从哪来

`http://localhost:11001` 跑的是 `openim-web-front:release-v3.8.3` 镜像，
label 显示它来自私有仓库 `openimsdk/openim-electron-enterprise`（404，拿不到源码）。

但好消息是：**`electron-demo` 就是它的开源对应版本**——包名 `OpenCorp-Base`、版本 `3.8.3`、
技术栈（React 18 + Electron 22 + Vite 4 + WASM SDK）与镜像里的产物完全一致。
改这个 demo 就能得到你要的前端 + 桌面端，不依赖那个私有镜像。

| 仓库 | 本地目录 | 用途 | 技术栈 | 许可证 |
|---|---|---|---|---|
| `openim-electron-demo` | `electron-demo/` | **Web 前端 + 桌面端**（Windows/Mac/Linux） | React 18 + Electron 22 + Vite 4 + Tailwind + zustand | AGPL-3.0 |
| `openim-flutter-demo` | `flutter-demo/` | **App**（iOS + Android 一套代码） | Flutter 3.6+ / Dart + `flutter_openim_sdk 3.8.3` | AGPL-3.0 |

## 1. electron-demo（改前端 + 桌面端）

- 官方提交：`fab37c5`（main 分支导入），308 文件，版本 `3.8.3`。
- 关键依赖：`@openim/electron-client-sdk` + `@openim/wasm-client-sdk`（均 `3.8.3-patch.15.1`）。
- 启动 / 构建脚本（package.json）：

前置（2026-11-24 已完成）：
- Node v22.22.2（WorkBuddy 内置，位于 C 盘用户目录）。
- **pnpm 10.28.0 已装到 D 盘**全局目录 `D:\VScode\npm-global`（npm 全局 prefix 本就在 D 盘），
  `which pnpm` → `/d/VScode/npm-global/pnpm`。版本与项目 `packageManager: pnpm@10.28.0` 精确匹配。
- pnpm 包缓存仓库（store）已配置到 `D:\work\pnpm-store`（`pnpm config set store-dir`），不占 C 盘。

```bash
cd /d/work/openim/im/electron-demo
pnpm install                # 已按 lockfile 装好（1067 个包）
pnpm dev                    # Web + Electron 开发模式（见下方 ⚠️ 本机限制）
pnpm build                  # Web 构建（已验证通过）
pnpm build:win              # 打包 Windows 桌面端
pnpm build:mac              # macOS
pnpm build:linux            # Linux
pnpm electron:smoke         # 桌面端冒烟测试
```

### 2026-11-24 实测验证结果

| 项目 | 结果 |
|---|---|
| `pnpm install --frozen-lockfile` | ✅ 20s，lockfile 命中缓存 |
| `pnpm build` | ✅ 81s，`dist/` 36MB + `dist-electron/`（主进程/preload/i18n 全部产出） |
| 静态托管 `dist/` | ✅ 首页 200（title=OpenCorp-Base）、openIM.wasm 35MB / sql-wasm / JS bundle 全部 200 |
| Web 开发模式 | ✅ 见下方"本机可用启动方式" |

### ⚠️ 本机 `pnpm dev` 直接跑会崩溃（环境限制，非代码问题）

直接执行 `pnpm dev`：Vite 能正常启动（5173 端口），但 `vite-electron-plugin` 会连带拉起
Electron 主进程，触发 `wmic.exe`——被本机 WorkBuddy 安全策略黑名单拦截，导致 Electron
进程里 `app` 为 undefined、报 `Cannot read properties of undefined (reading 'isPackaged')`，
把整个 dev 命令带挂。**换用没有该安全策略的普通终端，或把 wmic 加入白名单即可正常跑桌面模式。**

本机可用的纯 Web 启动方式（跳过 Electron 自动启动，官方支持的环境变量）：

```bash
cd /d/work/openim/im/electron-demo
VSCODE_DEBUG=1 pnpm dev      # 纯 Web，端口 7777（package.json debug.env 里配置）
# 浏览器打开 http://127.0.0.1:7777/
```

已验证：7777 首页 200（React Refresh + Vite client 正常），`/src/main.tsx`、
`/openIM.wasm`(35MB)、`/sql-wasm.wasm`、`/@vite/client` 全部 200。

- 前端页面源码：`src/`（`pages/`、`components/`、`i18n/`、`config/`、`hooks/` 等）。
- 打包配置：`electron-builder.json5`、`electron/`。
- ⚠️ SDK 版本是 `3.8.3-patch.15.1`，而服务端底座是 `v3.8.3-patch.18`——大版本一致，接入前确认 SDK 与服务端的兼容性。

## 2. flutter-demo（App）

- 官方提交：`6a6c53f`（main 分支导入），584 文件。
- 依赖：`flutter_openim_sdk ^3.8.3+hotfix.12`，本地插件 `openim_common`、`openim_live`。
- 页面源码：`lib/pages/`（chat / contacts / conversation / login / register / mine / global_search 等）。
- 平台目录：`android/`、`ios/` 均已包含，可直接出包。

前置：本机**未安装 Flutter**，需先到 https://docs.flutter.dev/get-started/install 安装（要求 Dart SDK ≥3.6）。iOS 打包另需 macOS + Xcode。

```bash
cd /d/work/openim/im/flutter-demo
flutter pub get
flutter run                 # 运行
flutter build apk           # Android 包
flutter build ios           # iOS 包（需 macOS + Xcode）
```

## 3. 关于 uni-app（上一轮结论）

- 现有 11001 是 **React 编译产物**，无法转成 uni-app 源码。
- 官方只有 `openim-sdk-unix`（uni-app x UTS 插件，仅 App 端）和 `open-im-sdk-uniapp`（老版），
  **没有完整的 uni-app 应用 demo**（`openim-uniapp-demo` 404）。
- 若要 uni-app，只能基于 SDK 自己写 UI；若目标是 H5，用 `openim-h5-demo`（Vue + Vite）更现实。

## 4. ⚠️ 许可证

`electron-demo` 与 `flutter-demo` 均为 **AGPL-3.0**。
对外分发（App 上架、桌面客户端发给用户）需遵守 AGPL 的开源义务；闭源商用需向 OpenIM 购买商业许可。

## 5. 来源与版本

| 仓库 | 来源 | 本地提交 |
|---|---|---|
| electron-demo | `codeload.../openim-electron-demo/tar.gz/refs/heads/main` | `fab37c5` |
| flutter-demo | `codeload.../openim-flutter-demo/tar.gz/refs/heads/main` | `6a6c53f` |

所有官方文件均未修改。
