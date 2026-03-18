# VPS 剩余价值计算器 Pro

一个可私有部署的网页工具，用来快速估算 VPS（或其他按天/按周期订阅服务）的**剩余价值**与**建议转让价**。

## 功能亮点

- 支持按「开通日期」或「到期日期」计算剩余天数
- 支持折旧系数、交易手续费、市场折扣
- 支持最低心理价保护（不低于你的底价）
- 本地保存参数（浏览器 localStorage）
- 纯前端页面 + 轻量 Node 静态服务，部署简单

---

## 远程一行命令安装（重点）

> 适用于 Ubuntu / Debian / CentOS / Rocky（带 systemd）

### 方式 A：交互式（脚本内设置端口）

不传 `--port`，脚本会中文提示你输入端口（默认 8080）：

```bash
curl -fsSL https://raw.githubusercontent.com/cshaizhihao/vps-value-calculator/main/install.sh | sudo bash
```

### 方式 B：非交互（直接指定端口）

```bash
curl -fsSL https://raw.githubusercontent.com/cshaizhihao/vps-value-calculator/main/install.sh | sudo bash -s -- --port 9090
```

### 方式 C：指定端口 + 安装目录

```bash
curl -fsSL https://raw.githubusercontent.com/cshaizhihao/vps-value-calculator/main/install.sh | sudo bash -s -- --port 8888 --dir /data/vps-calc
```

安装完成后访问：

`http://你的服务器IP:你设置的端口`

---

## 安装脚本增强逻辑（中文）

`install.sh` 会自动执行以下流程：

1. 校验权限（必须 root/sudo）
2. 校验端口合法性（1~65535）
3. 未指定端口时，进入中文交互输入
4. 若端口被占用，提示是否继续
5. 自动补齐依赖（`git` / `nodejs` / `curl`）
6. 拉取或更新项目代码到指定目录
7. 写入 `.env`（保存端口配置）
8. 生成并启动 `systemd` 服务
9. 自动尝试放行防火墙端口（`ufw` / `firewalld`）
10. 自动探测公网 IP 并输出公网访问地址
11. 输出排障命令（日志/网络）

### 常用参数

- `--port`：服务端口，默认 `8080`
- `--dir`：安装目录，默认 `/opt/vps-value-calculator`
- `--repo`：仓库地址（适用于你 fork 后替换）
- `--branch`：分支名，默认 `main`

---

## 本地安装（可选）

```bash
git clone https://github.com/cshaizhihao/vps-value-calculator.git
cd vps-value-calculator
sudo bash install.sh --port 9090
```

---

## 服务管理

```bash
# 查看状态
systemctl status vps-value-calculator

# 重启
systemctl restart vps-value-calculator

# 查看日志
journalctl -u vps-value-calculator -n 200 --no-pager
```

---

## 卸载

```bash
curl -fsSL https://raw.githubusercontent.com/cshaizhihao/vps-value-calculator/main/uninstall.sh | sudo bash
```

或在项目目录执行：

```bash
sudo bash uninstall.sh
```

---

## 公式

- 日均成本 = 总支付金额 ÷ 总周期（天）
- 未折旧剩余价值 = 日均成本 × 剩余天数
- 建议价 = 未折旧剩余价值 × 折旧系数 × (1 - 手续费率) × (1 - 市场折扣率)
- 若设置最低心理价，最终价格不低于该值

---

## License

MIT
