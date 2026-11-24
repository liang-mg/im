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

前置：本机已有 Node v22.22.2，但**未安装 pnpm**（需先 `npm i -g pnpm`，或改用 `npx pnpm`）。

```bash
cd /d/work/openim/im/electron-demo
npm i -g pnpm               # 若无 pnpm
pnpm install
pnpm dev                    # Web 开发模式
pnpm build                  # Web 构建
pnpm build:win              # 打包 Windows 桌面端
pnpm build:mac              # macOS
pnpm build:linux            # Linux
pnpm electron:smoke         # 桌面端冒烟测试
```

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
