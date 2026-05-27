# Hermes 客户端（Windows）

## 只需一步

**双击 `Hermes.bat`**（或桌面 **Hermes** 图标）

| 情况 | 会发生什么 |
|------|------------|
| **第一次** | 自动安装 Python、依赖、桌面图标（约 10–30 分钟，需联网） |
| **以后** | 直接启动 WebUI + Agent，打开浏览器 |

不需要 WSL，不需要其他 bat 文件。

浏览器地址：**http://localhost:8787**

---

## 文件夹说明

```
hermes/
├── Hermes.bat           ← 唯一入口（双击这个）
├── hermes-agent/        ← AI 智能体（WebUI 聊天时调用）
├── hermes-webui/        ← Web 界面（你看到的网页）
└── README-启动.md
```

---

## 原理（一句话）

**跑的是 hermes-webui**；聊天、工具调用等 AI 功能由它 **调用 hermes-agent** 完成。

---

## 环境要求

- Windows 10/11（64 位）
- 首次安装需 **联网**
- 磁盘建议 **5GB+** 空闲

---

## 故障排查

### 启动失败？

1. 保持联网，再次双击 **Hermes.bat**
2. 查看日志：`%TEMP%\hermes-setup-*.log` 或 `%LOCALAPPDATA%\hermes\webui-server.log`

### 浏览器空白？

再次双击 Hermes.bat（服务可能尚未就绪）

### 移动了文件夹？

把整个 hermes 文件夹挪到新路径后，再双击 **Hermes.bat** 即可（会自动重新配置）

---

## 维护（可选）

```powershell
powershell -File scripts\windows\admin.ps1 -Action Status
powershell -File scripts\windows\admin.ps1 -Action Stop
powershell -File scripts\windows\admin.ps1 -Action Restart
```
