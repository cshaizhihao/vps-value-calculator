#!/usr/bin/env bash
set -euo pipefail

APP_NAME="vps-value-calculator"
SERVICE_NAME="vps-value-calculator"
DEFAULT_PORT=8080
INSTALL_DIR="/opt/${APP_NAME}"
BRANCH="main"
REPO_URL="https://github.com/cshaizhihao/vps-value-calculator.git"
PORT="${PORT:-$DEFAULT_PORT}"
PORT_EXPLICIT=0

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
log(){ echo -e "${GREEN}[安装]${NC} $*"; }
warn(){ echo -e "${YELLOW}[提示]${NC} $*"; }
err(){ echo -e "${RED}[错误]${NC} $*"; }

usage(){
  cat <<EOF
一键安装 VPS 剩余价值计算器（中文增强版）

用法：
  bash install.sh [--port 端口] [--dir 安装目录] [--repo 仓库地址] [--branch 分支]

示例：
  bash install.sh --port 9090
  bash install.sh --port 8888 --dir /data/vps-calc

远程一行安装：
  curl -fsSL https://raw.githubusercontent.com/cshaizhihao/vps-value-calculator/main/install.sh | sudo bash
  curl -fsSL https://raw.githubusercontent.com/cshaizhihao/vps-value-calculator/main/install.sh | sudo bash -s -- --port 9090
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --port)
      PORT="$2"; PORT_EXPLICIT=1; shift 2;;
    --dir)
      INSTALL_DIR="$2"; shift 2;;
    --repo)
      REPO_URL="$2"; shift 2;;
    --branch)
      BRANCH="$2"; shift 2;;
    -h|--help)
      usage; exit 0;;
    *)
      err "未知参数: $1"; usage; exit 1;;
  esac
done

is_valid_port(){
  local p="$1"
  [[ "$p" =~ ^[0-9]+$ ]] && (( p >= 1 && p <= 65535 ))
}

is_port_in_use(){
  local p="$1"
  if command -v ss >/dev/null 2>&1; then
    ss -lnt | awk '{print $4}' | grep -qE "[:.]${p}$"
  elif command -v netstat >/dev/null 2>&1; then
    netstat -lnt 2>/dev/null | awk '{print $4}' | grep -qE "[:.]${p}$"
  else
    return 1
  fi
}

choose_port_interactive(){
  if [[ "$PORT_EXPLICIT" -eq 1 ]]; then
    return
  fi

  # 远程一行安装常见形态：curl ... | bash
  # 此时 stdin 不是 TTY，直接 read 会读不到输入并回退默认值。
  # 这里优先尝试从 /dev/tty 读取真实用户输入。
  if [[ ! -t 0 ]] && [[ ! -e /dev/tty ]]; then
    err "检测到非交互环境，且无法读取终端输入。"
    err "请显式传入 --port，例如：... | sudo bash -s -- --port 9090"
    exit 1
  fi

  echo
  warn "未指定 --port，将进入端口设置（直接回车使用默认 ${DEFAULT_PORT}）。"

  while true; do
    local input yn
    if [[ -t 0 ]]; then
      read -r -p "请输入安装端口 [${PORT}]: " input || true
    else
      read -r -p "请输入安装端口 [${PORT}]: " input < /dev/tty || true
    fi
    input="${input:-$PORT}"

    if ! is_valid_port "$input"; then
      err "端口不合法：$input（必须在 1~65535）"
      continue
    fi

    if is_port_in_use "$input"; then
      warn "端口 ${input} 似乎已被占用。"
      if [[ -t 0 ]]; then
        read -r -p "是否继续使用该端口？[y/N]: " yn || true
      else
        read -r -p "是否继续使用该端口？[y/N]: " yn < /dev/tty || true
      fi
      if [[ "${yn:-N}" =~ ^[Yy]$ ]]; then
        PORT="$input"
        break
      fi
      continue
    fi

    PORT="$input"
    break
  done
}

if [[ $EUID -ne 0 ]]; then
  err "请使用 root 或 sudo 执行安装脚本。"
  exit 1
fi

install_deps(){
  local missing=()
  command -v git >/dev/null || missing+=(git)
  command -v node >/dev/null || missing+=(nodejs)
  command -v curl >/dev/null || missing+=(curl)

  if (( ${#missing[@]} == 0 )); then
    log "依赖已就绪（git / node / curl）"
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

open_firewall_port(){
  log "检查防火墙并尝试放行端口 ${PORT}..."

  if command -v ufw >/dev/null 2>&1; then
    local ufw_state
    ufw_state="$(ufw status 2>/dev/null | head -n1 || true)"
    if echo "$ufw_state" | grep -qi "active"; then
      ufw allow "$PORT"/tcp >/dev/null 2>&1 || true
      log "已通过 ufw 放行 TCP ${PORT}"
      return
    fi
  fi

  if command -v firewall-cmd >/dev/null 2>&1 && systemctl is-active --quiet firewalld; then
    firewall-cmd --permanent --add-port="${PORT}"/tcp >/dev/null 2>&1 || true
    firewall-cmd --reload >/dev/null 2>&1 || true
    log "已通过 firewalld 放行 TCP ${PORT}"
    return
  fi

  warn "未检测到活动中的 ufw/firewalld，已跳过自动放行。"
}

detect_public_ip(){
  local public_ip
  public_ip="$(curl -4fsS --max-time 3 https://api.ipify.org 2>/dev/null || true)"
  if [[ -z "$public_ip" ]]; then
    public_ip="$(curl -4fsS --max-time 3 https://ip.sb 2>/dev/null || true)"
  fi
  if [[ -z "$public_ip" ]]; then
    public_ip="$(curl -4fsS --max-time 3 https://ifconfig.me 2>/dev/null || true)"
  fi
  echo "$public_ip"
}

post_check(){
  sleep 1
  if systemctl is-active --quiet "$SERVICE_NAME"; then
    local local_ip public_ip
    local_ip="$(hostname -I 2>/dev/null | awk '{print $1}')"
    public_ip="$(detect_public_ip)"

    log "安装完成 ✅ 服务已启动"
    echo
    echo "内网访问： http://${local_ip:-127.0.0.1}:${PORT}"
    if [[ -n "$public_ip" ]]; then
      echo "公网访问： http://${public_ip}:${PORT}"
    else
      warn "未能自动获取公网 IP（可能被网络策略限制）。"
    fi
    echo "本机测试： curl -I http://127.0.0.1:${PORT}"
    echo
    warn "若公网仍不可访问，请检查：云安全组 / 服务器防火墙 / 运营商端口策略。"
  else
    err "服务启动失败，请执行：journalctl -u ${SERVICE_NAME} -n 200 --no-pager"
    exit 1
  fi
}

main(){
  if ! is_valid_port "$PORT"; then
    err "端口不合法：$PORT（必须在 1~65535）"
    exit 1
  fi

  choose_port_interactive
  log "开始安装 ${APP_NAME}（端口：${PORT}）"
  install_deps
  deploy_code
  install_service
  open_firewall_port
  post_check
}

main "$@"
