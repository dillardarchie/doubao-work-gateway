# 云端部署（分叉版补全）

本目录补的是上游 `docs/cloud/README.md` 只说原则、没给成品文件的部分：Caddy 反代、systemd 单元、一键脚本。

## 前置

- 一台 **Debian 12 / Ubuntu 22.04+** 服务器，root 或 sudo
- 一个指向该服务器的域名（A 记录），80/443 可访问
- Node.js 22+（脚本会自动装）

## 一键部署

```bash
sudo bash deploy/setup.sh gw.example.com you@example.com
```

脚本会：装 Node 22 + Caddy → 建 `doubao` 系统账号 → 拉代码到 `/opt/doubao-work-gateway` →
生成 48~128 位 `DW_PROXY_TOKEN_FILE`（600）→ 装 systemd + Caddyfile → 自检。

## 部署后必须手动做两件事

1. **设管理员密码**（Caddyfile 里默认是占位哈希）：
   ```bash
   caddy hash-password --plaintext '你的强密码'
   # 把输出替换 /etc/caddy/Caddyfile 里的 $2a$14$REPLACE_WITH_BCRYPT_HASH
   systemctl reload caddy
   ```
2. **导入豆包账号**：无图形桌面的服务器不能开浏览器登录，要在本机（Windows/macOS）
   跑一份网关 → 面板「添加账号」登录 → 导出账号 JSON → 云端面板「导入 JSON」→ 逐个「核验备份」。

## 端口与安全

| 端口 | 用途 | 暴露 |
|---|---|---|
| 43862 | 管理面板 | **只经 Caddy + basic_auth**，不直接公网 |
| 43861 | 模型 API | 只经 Caddy `/v1/*`，仍需面板签发的 API Key |

- `DW_STATE_DIR=/var/lib/doubao-work` 存加密的账号会话与我方 Key；**备份时密钥文件与密文必须一起备份**。
- 反代会覆盖 `X-Doubao-Proxy-Token`，外部传的值不生效。
- 429 / 710022004 是豆包要求人工验证，需人工打开官网完成验证后在面板点「已完成验证」。

## 本机 → 云端同步（可选）

本机项目根放 `.cloud-target.json`：

```json
{ "origin": "https://gw.example.com", "user": "admin", "password": "你的密码" }
```

然后 `npm run secure-cloud` 收紧权限，再在面板里明确发起同步。同步会传输所选账号的登录资料，**确认目标是你自己的服务器**。
