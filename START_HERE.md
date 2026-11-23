# OpenIM 纯官方 IM 底座 · 从这里开始

> 本目录是**官方原版** `openimsdk/openim-docker`（main 分支，commit `9b69872`）的完整拷贝，
> 于 2026-11-23 从官方仓库导入。**不含任何二次开发定制**（无 OA、无 livekit、无自建镜像、无业务域名）。
>
> 导入版本：openim-server `v3.8.3-patch.18` / openim-chat `v1.8.4-patch.5`
> （与官方仓库 `.env` 默认值一致，即当前最新稳定版）。
> 官方仓库：https://github.com/openimsdk/openim-docker

---

## 1. 这是什么 / 不是什么

- ✅ 这是 OpenIM 官方提供的 **Docker Compose 部署编排**：一条命令把 IM 服务端、业务服务、Web/Admin 前端和依赖组件全部跑起来。
- ❌ 这不是聊天 App 源码，也不是二次开发后的成品。它是一个**可运行的官方 IM 底座**，供后续在其上做二开。
- 底座本身不修改 OpenIM 服务端代码；服务端镜像从官方 registry 拉取。要做服务端层面的深度改动，见第 6 节。

## 2. 目录结构

| 路径 | 说明 |
|---|---|
| `.env` | 全部镜像版本、端口、账号密码、外网地址配置（**启动前主要改这里**） |
| `docker-compose.yaml` | 官方编排，定义了 14 个服务 |
| `config/` | Prometheus / Alertmanager 监控配置 |
| `README_zh-CN.md` / `FAQ-CN.md` | 官方中文说明与常见问题 |
| `docs/` | 官方工程文件 |

Compose 包含的服务：

- **依赖层**：`mongo`、`redis`、`etcd`、`kafka`、`minio`
- **IM 应用层**：`openim-server`（IM 核心）、`openim-chat`（注册/登录等业务服务）
- **前端**：`openim-web-front`（Web 端）、`openim-admin-front`（管理后台）
- **监控**：`prometheus`、`alertmanager`、`grafana`、`node-exporter`

## 3. 启动（Linux / Windows / Mac，amd64 + arm64 均可）

前置条件：安装 Docker + Docker Compose 插件（[安装指南](https://docs.docker.com/compose/install/linux/)）。

```bash
# 1) 进入本目录
cd /d/work/openim/im

# 2) 修改 .env：把外网地址改成你的服务器 IP 或域名
#    MINIO_EXTERNAL_ADDRESS="http://你的IP:10005"
#    如走域名 + HTTPS，需自行配置 Nginx

# 3) 启动全部服务
docker compose up -d

# 4) 查看状态（全部 Up / healthy 即成功）
docker compose ps

# 5) 看日志
docker logs -f openim-server
docker logs -f openim-chat
```

停止 / 清理：

```bash
docker compose down          # 停止并移除容器（保留数据卷）
docker compose down -v       # 连带删除数据卷（⚠️ 会清库，慎用）
```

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

## 4. 验证是否跑通

- `docker compose ps` 全部 Up，其中 openim-server / openim-chat 为 healthy。
- 浏览器打开 `http://<你的IP>:11001`（Web 端）、`http://<你的IP>:11002`（管理后台）。
- 服务端接口探测：`curl http://<你的IP>:10002/health` 之类（具体健康检查路径见官方文档）。
- 详细测试步骤见官方 [快速测试服务器指南](https://docs.openim.io/guides/gettingStarted/quickTestServer)。

## 5. 常见问题

- 启动后 openim-chat 反复重连 openim-server → 通常是因为 IM 底座还没 ready，等 server healthy 后 `docker restart openim-chat`。
- 前端/images 502 → 检查 `.env` 的外网地址与 Nginx 配置；容器间服务名不要写成外网 IP。
- 更多见 `FAQ-CN.md`。

## 6. 后续二次开发的官方入口（重要）

OpenIM 官方设计上推荐**不改服务端源码**即可扩展业务，二开优先用这三种方式：

1. **REST API**：业务系统通过 `openim-server` 的 REST 接口（10002）创建群组、推送消息、管理用户。
2. **Webhook 回调**：在事件前后回调你的业务服务器，扩展业务形态（如自定义审核、消息落库）。
3. **自定义消息**：用 SDK 发送自定义类型消息，`openim-server` 把消息当作透传内容，无需改服务端代码即可承载业务数据。

若必须修改服务端逻辑（新增 RPC、改存储结构等），再去拉官方服务端 Go 源码单独开发：

```bash
# 官方服务端源码（Go，Apache-2.0），本底座不含，按需另行 clone
# https://github.com/openimsdk/open-im-server
# 官方 SDK（Go 内核）：https://github.com/openimsdk/openim-sdk-core
# 官方业务服务 chat：https://github.com/openimsdk/chat
```

> 说明：由于当前网络环境 `github.com` 的 git 协议不通，本次底座是通过官方 tarball 导入的。
> 后续如需拉取上述源码仓库，可到官方仓库页面下载 zip，或使用可访问 GitHub 的网络环境 clone。

## 7. 版本与来源

- 来源：`https://codeload.github.com/openimsdk/openim-docker/tar.gz/refs/heads/main`（官方 tarball）
- 上游 commit：`9b69872983a3a4984dc0b66848831ef69bf202cc`
- 导入后已初始化为本地 git 仓库，首次提交：`df126e5 chore: import official openim-docker v3.8.3-patch.18 baseline`
- 未修改官方任何文件内容；`.env` 保持官方默认值（含 `external_ip` 占位，启动前需按第 3 节修改）。
