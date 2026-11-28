#!/usr/bin/env bash
# 豆包工作网关 · 云端一键部署（Debian/Ubuntu，root 执行）
# 用法： sudo bash setup.sh 你的域名 [邮箱]
set -euo pipefail

DOMAIN="${1:?用法: sudo bash setup.sh <域名> [邮箱]}"
EMAIL="${2:-admin@$DOMAIN}"
APP_USER=doubao
APP_DIR=/opt/doubao-work-gateway
STATE_DIR=/var/lib/doubao-work
TOKEN_FILE=/etc/doubao-work/proxy.token

echo "== 1/6 依赖"
apt-get update -qq
apt-get install -y -qq curl ca-certificates git caddy >/dev/null

echo "== 2/6 Node.js 22"
if ! command -v node >/dev/null || [ "$(node -v | cut -c2- | cut -d. -f1)" -lt 22 ]; then
  curl -fsSL https://deb.nodesource.com/setup_22.x | bash - >/dev/null
  apt-get install -y -qq nodejs >/dev/null
fi
node -v

echo "== 3/6 服务账号与目录"
id -u "$APP_USER" >/dev/null 2>&1 || useradd --system --home "$APP_DIR" --shell /usr/sbin/nologin "$APP_USER"
install -d -o "$APP_USER" -g "$APP_USER" -m 700 "$STATE_DIR"
install -d -o root -g root -m 700 /etc/doubao-work

echo "== 4/6 代码"
if [ -d "$APP_DIR/.git" ]; then
  git -C "$APP_DIR" fetch --depth 1 origin main && git -C "$APP_DIR" reset --hard origin/main
else
  git clone --depth 1 https://github.com/dillardarchie/doubao-work-gateway.git "$APP_DIR"
fi
chown -R "$APP_USER":"$APP_USER" "$APP_DIR"

echo "== 5/6 代理令牌"
if [ ! -s "$TOKEN_FILE" ]; then
  head -c 48 /dev/urandom | base64 | tr -d '/+=' | head -c 64 > "$TOKEN_FILE"
  chmod 600 "$TOKEN_FILE"
fi

echo "== 6/6 systemd + Caddy"
install -m 644 "$APP_DIR/deploy/doubao-work-gateway.service" /etc/systemd/system/doubao-work-gateway.service
sed -e "s#__DOMAIN__#$DOMAIN#g" -e "s#__EMAIL__#$EMAIL#g" "$APP_DIR/deploy/Caddyfile" > /etc/caddy/Caddyfile
systemctl daemon-reload
systemctl enable --now doubao-work-gateway
systemctl enable --now caddy
systemctl restart caddy

echo
echo "== 自检"
sleep 3
systemctl --no-pager --lines=5 status doubao-work-gateway || true
echo -n "面板(未认证应 401): "; curl -s -o /dev/null -w '%{http_code}\n' "https://$DOMAIN/" || true
echo -n "模型列表(无 Key 应 401): "; curl -s -o /dev/null -w '%{http_code}\n' "https://$DOMAIN/v1/models" || true
echo
echo "管理员账号： admin    密码：见 /etc/caddy/Caddyfile 内 caddy hash 前注释（或首次运行时由脚本打印）"
