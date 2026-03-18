# VPS 剩余价值计算器 Pro

一个可私有部署的网页工具，用来快速估算 VPS（或其他按天/按周期订阅服务）的**剩余价值**与**建议转让价**。

## 功能亮点

- 支持按「开通日期」或「到期日期」计算剩余天数
- 支持折旧系数、交易手续费、市场折扣
- 支持最低心理价保护（不低于你的底价）
- 本地保存参数（浏览器 localStorage）
- 纯前端页面 + 轻量 Node 静态服务，部署简单

---

## 一键安装（重点）

> 适用于 Ubuntu / Debian / CentOS / Rocky（带 systemd）

### 1）克隆仓库

```bash
git clone https://github.com/cshaizhihao/vps-value-calculator.git
cd vps-value-calculator
```

### 2）执行安装脚本（可自定义端口）

```bash
sudo bash install.sh --port 9090
```

你也可以自定义安装目录：

```bash
sudo bash install.sh --port 8888 --dir /data/vps-calc
```

### 3）访问页面

`http://你的服务器IP:你设置的端口`

---

## 安装脚本说明（中文逻辑）

`install.sh` 会自动执行以下流程：

1. 校验参数（端口范围、权限）
2. 自动补齐依赖（`git` / `nodejs`）
3. 拉取或更新项目代码到指定目录
4. 写入 `.env`（记录你设置的端口）
5. 生成并启动 `systemd` 服务
6. 输出访问地址与故障排查提示

### 常用参数

- `--port`：服务端口，默认 `8080`
- `--dir`：安装目录，默认 `/opt/vps-value-calculator`
- `--repo`：仓库地址（适用于你 fork 后替换）
- `--branch`：分支名，默认 `main`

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
