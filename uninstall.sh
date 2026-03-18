#!/usr/bin/env bash
set -euo pipefail
SERVICE_NAME="vps-value-calculator"
INSTALL_DIR="/opt/vps-value-calculator"

if [[ $EUID -ne 0 ]]; then
  echo "请使用 root 或 sudo 执行。"; exit 1
fi

systemctl stop "$SERVICE_NAME" 2>/dev/null || true
systemctl disable "$SERVICE_NAME" 2>/dev/null || true
rm -f "/etc/systemd/system/${SERVICE_NAME}.service"
systemctl daemon-reload

rm -rf "$INSTALL_DIR"
echo "已卸载 ${SERVICE_NAME}。"
