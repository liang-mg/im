# 在手机上判断跟 Google / FCM 的连接是否正常

## 一、为什么普通"测网速"看不出来

先记住一个关键点：

- 你打开 `google.com` 网页能通 → 只代表 **HTTPS 请求**通
- FCM 推送走的是另一条路：**Google 服务器主动保持一条到手机的 TCP 长连接**（`mtalk.google.com`，端口 5228-5230）
- 这两条路完全独立。网页能开，**不代表 FCM 能收到推送**

所以要用下面的方法专门测 FCM 那条路。

---

## 二、最简单：看 FCM 有没有注册成功（不用 adb）

### 方法 1：系统设置里看

1. 手机 设置 → 应用管理 → 找到你的 IM App
2. 看有没有「**推送通知**」「**Google 推送**」相关的开关
3. 部分国产 ROM 会显示「此应用使用 Google 推送服务」之类的说明

### 方法 2：看通知通道（我用的方法）

```bat
adb -s <手机> shell "dumpsys notification | grep -A3 'AppSettings: com.xgim.app'"
```

如果看到：
```
Delegate: com.google.android.gms enabled=true
```
说明系统把通知委托给 GMS（Google Play 服务）处理，这是 FCM 正常的前提。

---

## 三、关键：测 FCM 长连接端口（需要 adb）

这是我判断你 realme 手机不通的依据。

### 步骤 1：看域名解析到哪

```bat
adb -s <手机> shell "ping -c 1 mtalk.google.com"
```

| 结果 | 含义 |
|---|---|
| 真实 Google IP（如 `142.250.x.x`） | 解析正常 |
| `198.18.x.x` | **fake-ip 假地址**，需要代理接管，否则不通 |

### 步骤 2：测 5228 端口通不通

```bat
adb -s <手机> shell "timeout 3 sh -c 'echo > /dev/tcp/mtalk.google.com/5228' 2>/dev/null && echo OPEN || echo CLOSED"
```

- `OPEN` → FCM 长连接通 ✅
- `CLOSED` → **不通，收不到推送** ❌

端口 5228/5229/5230 三个都可以测，任何一个 OPEN 就行。

### 步骤 3：看 GMS 进程在不在

```bat
adb -s <手机> shell "pidof com.google.android.gms"
```

没输出 = Google Play 服务没运行，FCM 不可能工作。

---

## 四、最准确：看系统日志里 FCM 的真实行为

用 adb 抓日志，过滤 GCM/FCM 关键字：

```bat
:: 先清日志
adb -s <手机> logcat -c

:: 发一条推送（让服务端给你发消息）

:: 等 10 秒后抓日志
adb -s <手机> logcat -d -v brief | findstr /i "c2dm GOOGLE_C2DM FCM-Notification CANCELLED"
```

### 怎么解读

| 日志 | 含义 |
|---|---|
| `GOOGLE_C2DM` 唤醒锁 + `FCM-Notification` | ✅ 推送成功送达并显示 |
| `result=CANCELLED ... c2dm.intent.RECEIVE` | ❌ 消息到了但被系统拦截（小米省电限制） |
| 完全没有 c2dm 日志 | ❌ 消息根本没到手机（长连接不通/token 失效） |

---

## 五、不用 adb 的土办法：发消息看延迟

最简单粗暴的判断：

1. 把 App **彻底杀掉**（不是退后台，是强制停止）
2. 让别人给你发消息
3. 掐表看多久收到

| 结果 | 判断 |
|---|---|
| 几秒收到 | ✅ FCM 正常 |
| 几分钟才收到 / 收不到 | ❌ FCM 不通（长连接或 token 问题） |

---

## 六、你的 realme 实测结果

我帮你测过的结果：

```
mtalk.google.com → 198.18.0.63   ← fake-ip 假地址
端口 5228/5229/5230 → 全部 CLOSED  ← 长连接不通
google.com 网页 → 200             ← 只有 HTTPS 通
```

**结论：你的代理是 fake-ip 模式，只接管了 HTTPS 请求，没有接管 GMS 系统进程的 5228 长连接，所以 FCM 推送送不到。**

---

## 七、如果想让 FCM 通，要做什么

1. 代理软件换成能接管 TUN 全局流量的模式（不是 fake-ip 单纯 DNS 劫持）
2. 确认 `mtalk.google.com:5228-5230` 的流量走代理隧道
3. 改完后**重启手机**，让 FCM 重新建立长连接
4. 用上面的方法 2/3 验证端口变成 OPEN

如果代理调不通，建议直接用极光推送（项目里已有依赖和服务端配置），不依赖 Google 长连接。
