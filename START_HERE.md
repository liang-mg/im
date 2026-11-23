# OpenIM 纯官方工程 · 从这里开始

> 本目录是**纯官方原版**代码集合，于 2026-11-23 从官方仓库导入，**不含任何二次开发定制**
> （无 OA、无 livekit、无自建镜像、无业务域名）。
>
> 包含：部署编排 + 服务端源码 + 业务服务源码 + 客户端 SDK 源码。
> 前端（Web / Admin）官方未开源，只有 Docker 镜像。

---

## 1. 目录结构

| 路径 | 内容 | 许可证 | 文件数 |
|---|---|---|---|
| `docker-compose.yaml` / `.env` / `config/` | 官方部署编排（14 个服务） | — | — |
| `open-im-server/` | **服务端 Go 源码**（IM 核心） | Apache-2.0 | 692 |
| `chat/` | **业务服务 Go 源码**（注册/登录/管理 API） | Apache-2.0 | 253 |
| `sdk-core/` | **客户端 SDK 核心 Go 源码**（iOS/Android/PC/Web 共用） | AGPL-3.0 | 324 |
| `README_zh-CN.md` / `FAQ-CN.md` | 官方中文说明与常见问题 | — | — |

四个源码目录各自是**独立 git 仓库**（根仓库已用 `.gitignore` 屏蔽，避免嵌套混乱）。

## 2. 部署拓扑（Compose 14 个服务）

- **依赖层**：`mongo`、`redis`、`etcd`、`kafka`、`minio`
- **IM 应用层**：`openim-server`（IM 核心）、`openim-chat`（业务服务）
- **前端**：`openim-web-front`（Web 端）、`openim-admin-front`（管理后台）
- **监控**：`prometheus`、`alertmanager`、`grafana`、`node-exporter`

默认端口（见 `.env`）：

| 端口 | 用途 |
|---|---|
| 10001 | OpenIM 消息网关（WebSocket） |
| 10002 | OpenIM API（REST） |
| 10005 | MinIO 对象存储 |
| 10008 | Chat 业务服务 API |
| 10009 | Admin 管理后台 API |
| 11001 | Web 前端 |
| 11002 | Admin 管理后台前端 |

## 3. 启动（镜像方式，最快）

前置：Docker + Docker Compose 插件（本机已装 Docker v29.4.0）。

```bash
cd /d/work/openim/im

# 1) 修改 .env：把外网地址改成你的服务器 IP 或域名
#    MINIO_EXTERNAL_ADDRESS="http://你的IP:10005"

# 2) 启动
docker compose up -d

# 3) 查状态（全部 Up / healthy 即成功）
docker compose ps

# 4) 看日志
docker logs -f openim-server
docker logs -f openim-chat
```

停止 / 清理：

```bash
docker compose down        # 停止并移除容器（保留数据卷）
docker compose down -v     # 连带删除数据卷（⚠️ 会清库，慎用）
```

## 4. Go 编译环境（重要）

**本机已切换为 64 位 Go**，直接用系统 `go` 即可，无需任何临时变量：

```
go version go1.27.4 windows/amd64
GOROOT=D:\work\go
GOPATH=D:\work\go-workspace
```

- 旧 32 位 Go 备份在 `D:\work\go-386-backup`（如遇问题可临时回滚）。
- 为什么必须 64 位：32 位地址空间不足，编译 `open-im-server` 时编译器会崩溃。

编译验证（已实测通过）：

```bash
# 服务端 IM 核心（产出约 91MB）
cd /d/work/openim/im/open-im-server
go build -o bin/openim-api ./cmd/openim-api

# 业务服务（产出约 86MB）
cd /d/work/openim/im/chat
go build -o bin/chat-api ./cmd/api/chat-api
```

> 若 `go` 仍报 `no such tool "compile"`，说明 `GOROOT` 环境变量被指向了旧路径，
> 检查系统环境变量 `GOROOT` 应为 `D:\work\go`。

## 5. 验证是否跑通

- `docker compose ps` 全部 Up，其中 openim-server / openim-chat 为 healthy。
- 浏览器打开 `http://<你的IP>:11001`（Web 端）、`http://<你的IP>:11002`（管理后台）。
- 详细测试步骤见官方 [快速测试服务器指南](https://docs.openim.io/guides/gettingStarted/quickTestServer)。

## 6. 常见问题

- openim-chat 反复重连 openim-server → IM 底座未 ready，等 server healthy 后 `docker restart openim-chat`。
- 前端 502 → 检查 `.env` 外网地址与 Nginx 配置；容器间用服务名，不要写外网 IP。
- 更多见 `FAQ-CN.md`。

## 7. 二次开发路径

### 方式一：不改服务端（官方推荐）

1. **REST API**：通过 `openim-server` 的 REST 接口（10002）建群、推消息、管用户。
2. **Webhook 回调**：在事件前后回调你的业务服务器，扩展审核、落库等业务。
3. **自定义消息**：用 SDK 发自定义类型消息，服务端透传，无需改服务端代码。

### 方式二：改源码（本目录已具备条件）

| 要改什么 | 改哪个目录 | 说明 |
|---|---|---|
| IM 核心逻辑、新增 RPC | `open-im-server/` | Go，Apache-2.0，可自由改 |
| 注册登录、管理接口、业务 API | `chat/` | Go，Apache-2.0，可自由改 |
| 客户端 SDK（消息/会话/同步） | `sdk-core/` | Go，**AGPL-3.0**，见下方警告 |
| Web / 管理后台界面 | ❌ 无源码 | 官方只提供镜像；要改前端需另找官方商业版或基于镜像定制 |

### ⚠️ 许可证差异（必须注意）

- `open-im-server`、`chat`：**Apache-2.0**，闭源商用友好。
- `sdk-core`：**AGPL-3.0 或商业双授权**。对外分发（打包进 App/客户端给用户）需公开你对 SDK 的修改源码并保持 AGPL；网络服务形式提供同样触发开源义务。闭源商用需向 OpenIM 购买商业许可（contact@openim.io）。

## 8. 版本与来源

| 仓库 | 来源 | 本地提交 |
|---|---|---|
| openim-docker（部署） | `codeload.../openim-docker/tar.gz/refs/heads/main` | `df126e5` / `9352e91` |
| open-im-server | `codeload.../open-im-server/tar.gz/refs/heads/main` | `880e214` |
| chat | `codeload.../chat/tar.gz/refs/heads/main` | `0222459` |
| sdk-core | `codeload.../openim-sdk-core/tar.gz/refs/heads/main` | `bc98d8e` / `4acc76e` |

- 镜像版本（`.env`）：`openim-server:v3.8.3-patch.18`、`openim-chat:v1.8.4-patch.5`、`openim-web-front:release-v3.8.3`、`openim-admin-front:release-v1.8.4-patch.2`。
- 所有官方文件均未修改；`.env` 保持官方默认值（含 `external_ip` 占位，启动前需按第 3 节修改）。
- 说明：当前网络 `github.com` git 协议不通，全部通过官方 tarball 导入。
- 已知小瑕疵：`open-im-server/CHANGELOG.md` 上游是悬空符号链接（指向不存在的文件），Windows 解压时已跳过，不影响使用。
