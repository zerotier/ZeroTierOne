# JVN Custom ZeroTier One Packaging & Repository Assets

本目录保存基于 ZeroTier One `1.16.2` 定制 JVN 自定义 `planet` 的源码补丁、RPM 打包配置及 Linux 软件源维护文件（与 Google Drive `JVN/` 及 Cloudflare R2 `https://jvn-release.jsnowly.com/Linux` 保持同步）：

- [`Resources/planet`](Resources/planet)：JVN 自定义 root planet 文件（已通过补丁嵌入 [`../node/Topology.cpp`](../node/Topology.cpp) 的 `ZT_DEFAULT_WORLD`）。
- [`patches/0001-embed-jvn-planet.patch`](patches/0001-embed-jvn-planet.patch)：将 JVN 自定义 `planet` 嵌入 `node/Topology.cpp` 的源码补丁。
- [`packaging/zerotier-one.spec`](packaging/zerotier-one.spec)：面向 openSUSE（Leap 15/16、Tumbleweed）、SUSE（SLES 15/16）及 Enterprise Linux（RHEL / CentOS Stream / Rocky Linux / AlmaLinux 8/9/10，`x86_64`）的 RPM 打包 spec。
- [`Linux/`](Linux/README.md)：Linux 软件源说明、`install.sh` 一键安装脚本、仓库 GPG 公钥 [`RPM-GPG-KEY-jvn`](Linux/RPM-GPG-KEY-jvn) 与各发行版 `.repo` 模板文件。
