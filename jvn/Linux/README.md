# JVN ZeroTier One Linux 软件源（RPM Repository）

本目录为基于 **ZeroTier One 1.16.2** 编译并内置自定义 `planet`（位于 `Resources/planet`）的 Linux RPM 软件源，已使用专用 RSA-4096 GPG 密钥对所有 RPM 软件包及软件源元数据（`repomd.xml.asc`）进行签名。

## 适用发行版（x86_64）

| 发行版系列 | 版本 | 软件源子目录 | 包管理器 |
| --- | --- | --- | --- |
| **openSUSE Tumbleweed** | Rolling | `opensuse/tumbleweed/x86_64/` | `zypper` |
| **openSUSE Leap** | 15.x / 16.x | `opensuse/leap-15/x86_64/`、`opensuse/leap-16/x86_64/` | `zypper` |
| **SUSE Linux Enterprise (SLES)** | 15 / 16 | `sles/15/x86_64/`、`sles/16/x86_64/` | `zypper` |
| **RHEL / CentOS Stream / Rocky Linux / AlmaLinux** | 8 / 9 / 10 | `el/8/x86_64/`、`el/9/x86_64/`、`el/10/x86_64/` | `dnf` / `yum` / `microdnf` |

## 部署方法

将本目录（`Release/Linux/` 下的全部文件）放到 Web 服务器（如 Nginx、Caddy、Apache、对象存储静态托管等），当前托管访问根地址为 `https://jvn-release.jsnowly.com/Linux`。

### 方式一：使用自动安装脚本（推荐）

```bash
curl -fsSL https://jvn-release.jsnowly.com/Linux/install.sh | sudo bash
```

或者在本地挂载路径下直接安装：

```bash
sudo ./install.sh --baseurl /path/to/Release/Linux
```

### 方式二：手动配置

#### 1. 导入 GPG 公钥

```bash
sudo rpm --import https://jvn-release.jsnowly.com/Linux/RPM-GPG-KEY-jvn
```

#### 2. 配置软件源

可直接使用 `repo-files/` 中对应发行版的 `.repo` 模板（已预配置为 `https://jvn-release.jsnowly.com/Linux`）：

- **RHEL / CentOS Stream / Rocky Linux / AlmaLinux（示例：10）**：

```ini
# /etc/yum.repos.d/jvn-zerotier.repo
[jvn-zerotier]
name=JVN ZeroTier One (RHEL / CentOS Stream / Rocky Linux / AlmaLinux 10)
baseurl=https://jvn-release.jsnowly.com/Linux/el/10/$basearch/
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=https://jvn-release.jsnowly.com/Linux/RPM-GPG-KEY-jvn
```

安装并启动：

```bash
sudo dnf install -y zerotier-one
sudo systemctl enable --now zerotier-one
```

- **openSUSE Tumbleweed / Leap / SUSE SLES（示例：Tumbleweed）**：

```ini
# /etc/zypp/repos.d/jvn-zerotier.repo
[jvn-zerotier]
name=JVN ZeroTier One (openSUSE Tumbleweed)
enabled=1
autorefresh=1
baseurl=https://jvn-release.jsnowly.com/Linux/opensuse/tumbleweed/$basearch/
gpgcheck=1
gpgkey=https://jvn-release.jsnowly.com/Linux/RPM-GPG-KEY-jvn
type=rpm-md
```

安装并启动：

```bash
sudo zypper --gpg-auto-import-keys refresh
sudo zypper install -y zerotier-one
sudo systemctl enable --now zerotier-one
```

## 验证自定义 Planet

安装并启动服务后，可执行以下命令确认已使用自定义 `planet`：

```bash
sudo zerotier-cli info -j
sudo zerotier-cli listpeers
```

## 系统级运行说明

- `zerotier-one` 以系统级 `systemd` 服务运行（状态目录 `/var/lib/zerotier-one`），不会向任何普通用户目录写入文件。
- 安装脚本与 CLI 工具（`zerotier-cli`、`zerotier-idtool`）均要求 `root`/`sudo` 权限，已在 `/usr/local/bin` 与 `/usr/sbin` 注册。
- 安装脚本会自动配置开机加载 `tun` 内核模块（`/etc/modules-load.d/zerotier-tun.conf` 与 `systemd` drop-in `/etc/systemd/system/zerotier-one.service.d/10-tun.conf`）并检查就绪 `/dev/net/tun`。
