# openim-sdk-core 二次开发备忘

> 本目录是官方 `openimsdk/openim-sdk-core`（main 分支）的完整原版拷贝，
> 2026-11-23 通过官方 tarball 导入，独立 git 仓库，首次提交 `bc98d8e`。
> 官方仓库：https://github.com/openimsdk/openim-sdk-core

## 1. 它是什么

OpenIM 的 **Go 客户端 SDK 核心层**，被 iOS / Android / PC / Web(WASM) 等上层 SDK 共用。
它跑在客户端，负责网络心跳与重连、消息编解码、本地消息存储、消息与关系链同步、跨平台回调。
与 `im/` 根目录的 `open-im-server`（服务端底座）通过 WebSocket + HTTP API 通信。

## 2. 许可证（二开前必读）

- 本仓库是 **AGPL-3.0 或商业双授权**（LICENSE 文件为 GNU AGPL v3 原文），
  与服务端 open-im-server 的 Apache-2.0 **不同**。
- AGPL 允许修改、闭源内部使用、商用，但：
  - **对外分发**（如打包进 App / 桌面客户端发给用户）时，需公开你对该 SDK 的修改源码，并保持 AGPL；
  - 若改造后**以网络服务形式**向用户提供交互，同样触发源码公开义务；
  - 必须保留版权与许可声明。
- 若需闭源商用，需向 OpenIM 购买商业许可（contact@openim.io）。
- ⚠️ 若你打算像旧项目那样做桌面客户端分发，这一点务必先评估法务风险。

## 3. 本地编译环境（实测，Windows）

- 机器现状：Go `go1.27.4 windows/386`（32 位）+ MinGW `x86_64-w64-mingw32`（64 位），
  GOPATH `D:\work\go-workspace`。
- go.mod 要求：`go 1.23.0`，toolchain `go1.24.0`（`GOTOOLCHAIN=auto` 会自动拉取）。
- **坑**：默认 386 编译时，`open_im_sdk` 等核心库能过，但 `msgtest/main`、`integration_test`
  这类可执行程序在链接阶段失败——`gcc -m32` 找不到 32 位的 `libmingwex.a` / `libmingw32.a`
  （64 位 MinGW 不带 32 位库）。
- **解法**：编译时显式指定 64 位，全包即可通过：

  ```bash
  cd /d/work/openim/im/sdk-core
  GOARCH=amd64 CGO_ENABLED=1 GOFLAGS=-mod=mod go build ./...
  ```

- 只改核心库、不做可执行测试时，默认 386 也能编译 `./open_im_sdk/...` 和 `./sdk_struct/...`。

## 4. 二次开发常用入口

| 路径 | 用途 |
|---|---|
| `open_im_sdk` | 对外接口层：登录、消息、会话、好友、群组、用户等 API |
| `open_im_sdk_callback` | 回调接口：监听消息、连接状态、同步进度等 |
| `internal` | 核心实现：消息同步、本地存储(conversation/message)、网络管理 |
| `sdk_struct` | 全局结构体定义（消息、会话、用户信息等） |
| `pkg` | 公共工具包 |
| `wasm/` | WebAssembly 构建（`make wasm` / Windows 用 `mingw32-make wasm`） |
| `test/` | 模拟 App 登录并调用接口的单元测试 |

## 5. 联调方式

1. 先启动服务端底座：`cd im && docker compose up -d`。
2. 进 `test/` 改配置，指向你的服务端：
   ```json
   { "APIADDR": "http://服务端:10002", "WSADDR": "ws://服务端:10001", "UserID": "测试用户" }
   ```
3. 跑测试用例：`GOARCH=amd64 go test -run Test_GetAllConversationList`（在 test 目录）。
4. 平台打包：Android/iOS 见 `docs/gomobile-android-ios-setup.md`；PC 端见 `openim-sdk-cpp` 仓库。

## 6. 来源与版本

- 来源：`https://codeload.github.com/openimsdk/openim-sdk-core/tar.gz/refs/heads/main`（官方 tarball）
- 导入时 main 分支，最近上游提交约 2026-11-17（含 HTTP 上传取消 / ZIP 上传等改动）。
- 本目录未修改任何官方文件；所有二开改动请在新提交中进行，便于与上游对比。
