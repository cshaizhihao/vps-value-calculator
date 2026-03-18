#!/usr/bin/env bash
set -euo pipefail

APP_NAME="vps-value-calculator"
SERVICE_NAME="vps-value-calculator"
DEFAULT_PORT=8080
INSTALL_DIR="/opt/${APP_NAME}"
BRANCH="main"
REPO_URL="https://github.com/cshaizhihao/vps-value-calculator.git"
PORT="${DEFAULT_PORT}"

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
log(){ echo -e "${GREEN}[安装]${NC} $*"; }
warn(){ echo -e "${YELLOW}[提示]${NC} $*"; }
err(){ echo -e "${RED}[错误]${NC} $*"; }

usage(){
  cat <<EOF
一键安装 VPS 剩余价值计算器

用法：
  bash install.sh [--port 端口] [--dir 安装目录] [--repo 仓库地址] [--branch 分支]

示例：
  bash install.sh --port 9090
  bash install.sh --port 8888 --dir /data/vps-calc
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --port) PORT="$2"; shift 2;;
    --dir) INSTALL_DIR="$2"; shift 2;;
    --repo) REPO_URL="$2"; shift 2;;
    --branch) BRANCH="$2"; shift 2;;
    -h|--help) usage; exit 0;;
    *) err "未知参数: $1"; usage; exit 1;;
  esac
done

if ! [[ "$PORT" =~ ^[0-9]+$ ]] || (( PORT < 1 || PORT > 65535 )); then
  err "端口不合法：$PORT（必须在 1~65535）"; exit 1
fi

if [[ $EUID -ne 0 ]]; then
  err "请使用 root 或 sudo 执行安装脚本。"; exit 1
fi

install_deps(){
  local missing=()
  command -v git >/dev/null || missing+=(git)
  command -v node >/dev/null || missing+=(nodejs)

  if (( ${#missing[@]} == 0 )); then
    log "依赖已就绪（git / node）"
    return
  fi

  warn "缺少依赖：${missing[*]}，开始自动安装..."

  if command -v apt-get >/dev/null; then
    apt-get update -y
    apt-get install -y git curl ca-certificates gnupg
    if ! command -v node >/dev/null; then
      curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
      apt-get install -y nodejs
    fi
  elif command -v dnf >/dev/null; then
    dnf install -y git curl nodejs
  elif command -v yum >/dev/null; then
    yum install -y git curl nodejs
  else
    err "不支持的系统包管理器，请手动安装 git 与 nodejs 后重试。"
    exit 1
  fi
}

deploy_code(){
  if [[ -d "$INSTALL_DIR/.git" ]]; then
    log "检测到已安装目录，执行增量更新..."
    git -C "$INSTALL_DIR" fetch --all --prune
    git -C "$INSTALL_DIR" checkout "$BRANCH"
    git -C "$INSTALL_DIR" pull origin "$BRANCH"
  else
    log "拉取项目代码到：$INSTALL_DIR"
    rm -rf "$INSTALL_DIR"
    git clone -b "$BRANCH" "$REPO_URL" "$INSTALL_DIR"
  fi

  cat > "$INSTALL_DIR/.env" <<EOF
PORT=$PORT
HOST=0.0.0.0
EOF
}

install_service(){
  log "写入 systemd 服务：$SERVICE_NAME"
  cat > "/etc/systemd/system/${SERVICE_NAME}.service" <<EOF
[Unit]
Description=VPS Value Calculator Web Service
After=network.target

[Service]
Type=simple
WorkingDirectory=$INSTALL_DIR
EnvironmentFile=$INSTALL_DIR/.env
ExecStart=/usr/bin/env node $INSTALL_DIR/server.js
Restart=always
RestartSec=3
User=root

[Install]
WantedBy=multi-user.target
EOF

  systemctl daemon-reload
  systemctl enable "$SERVICE_NAME"
  systemctl restart "$SERVICE_NAME"
}

post_check(){
  sleep 1
  if systemctl is-active --quiet "$SERVICE_NAME"; then
    log "安装完成 ✅ 服务已启动"
    echo
    echo "访问地址： http://$(hostname -I | awk '{print $1}'):${PORT}"
    echo "本机测试： curl -I http://127.0.0.1:${PORT}"
    echo
    warn "如无法访问，请检查云防火墙/安全组是否放行端口 ${PORT}。"
  else
    err "服务启动失败，请执行：journalctl -u ${SERVICE_NAME} -n 200 --no-pager"
    exit 1
  fi
}

main(){
  log "开始安装 ${APP_NAME}（端口：${PORT}）"
  install_deps
  deploy_code
  install_service
  post_check
}

main "$@"
