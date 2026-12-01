#!/usr/bin/env bash
set -euo pipefail

# JVN ZeroTier One Linux Repository & Runtime Installer
# Supports: openSUSE (Tumbleweed, Leap 15/16), SUSE (SLES 15/16), RHEL (8/9/10), CentOS Stream (8/9/10), Rocky Linux (8/9/10), AlmaLinux (8/9/10)

REPO_BASE_URL="${REPO_BASE_URL:-}"
REPO_ONLY=0

usage() {
  cat <<'EOF'
Usage: install.sh [OPTIONS]

Options:
  --baseurl <URL|PATH>   Base URL (http(s)://...) or local path to Release/Linux
  --repo-only            Only configure the software repository without installing zerotier-one
  -h, --help             Show this help message

Examples:
  sudo ./install.sh --baseurl https://jvn-release.jsnowly.com/Linux
  sudo ./install.sh --baseurl /mnt/Release/Linux
  curl -fsSL https://jvn-release.jsnowly.com/Linux/install.sh | sudo bash
  curl -fsSL https://jvn-release.jsnowly.com/Linux/install.sh | sudo REPO_BASE_URL=https://jvn-release.jsnowly.com/Linux bash
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --baseurl)
      REPO_BASE_URL="${2:-}"
      shift 2
      ;;
    --repo-only)
      REPO_ONLY=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [ -z "$REPO_BASE_URL" ]; then
  SCRIPT_DIR=""
  if [ -n "${BASH_SOURCE[0]:-}" ]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || true)"
  fi
  if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/RPM-GPG-KEY-jvn" ]; then
    REPO_BASE_URL="file://$SCRIPT_DIR"
  else
    REPO_BASE_URL="https://jvn-release.jsnowly.com/Linux"
  fi
elif [[ "$REPO_BASE_URL" != http://* && "$REPO_BASE_URL" != https://* && "$REPO_BASE_URL" != file://* ]]; then
  REPO_BASE_URL="file://$(cd "$REPO_BASE_URL" && pwd)"
fi

REPO_BASE_URL="${REPO_BASE_URL%/}"

if [ "$(id -u)" -ne 0 ]; then
  echo "ERROR: Please run as root (e.g. with sudo)." >&2
  exit 1
fi

ARCH="$(uname -m)"
if [ "$ARCH" != "x86_64" ]; then
  echo "ERROR: Unsupported architecture '$ARCH'. Currently only x86_64 is published in this repository." >&2
  exit 1
fi

if [ ! -r /etc/os-release ]; then
  echo "ERROR: Cannot read /etc/os-release." >&2
  exit 1
fi

# shellcheck disable=SC1091
. /etc/os-release

DIST_ID="${ID:-}"
VERSION_ID="${VERSION_ID:-}"
MAJOR_VER="${VERSION_ID%%.*}"

REPO_SUBPATH=""
PKG_MGR=""

case "$DIST_ID" in
  opensuse-tumbleweed|opensuse-microos|tumbleweed)
    REPO_SUBPATH="opensuse/tumbleweed/\$basearch"
    PKG_MGR="zypper"
    ;;
  opensuse-leap|opensuse)
    case "$MAJOR_VER" in
      15) REPO_SUBPATH="opensuse/leap-15/\$basearch" ;;
      16) REPO_SUBPATH="opensuse/leap-16/\$basearch" ;;
      *)
        echo "ERROR: Unsupported openSUSE Leap version '$VERSION_ID' (supported: 15.x, 16.x, Tumbleweed)." >&2
        exit 1
        ;;
    esac
    PKG_MGR="zypper"
    ;;
  sles|sled|sles_sap|suse)
    case "$MAJOR_VER" in
      15) REPO_SUBPATH="sles/15/\$basearch" ;;
      16) REPO_SUBPATH="sles/16/\$basearch" ;;
      *)
        echo "ERROR: Unsupported SUSE / SLES version '$VERSION_ID' (supported: 15.x, 16.x)." >&2
        exit 1
        ;;
    esac
    PKG_MGR="zypper"
    ;;
  rhel|almalinux|rocky|centos|centos-stream|ol)
    case "$MAJOR_VER" in
      8) REPO_SUBPATH="el/8/\$basearch" ;;
      9) REPO_SUBPATH="el/9/\$basearch" ;;
      10) REPO_SUBPATH="el/10/\$basearch" ;;
      *)
        echo "ERROR: Unsupported Enterprise Linux version '$VERSION_ID' (supported: 8, 9, 10)." >&2
        exit 1
        ;;
    esac
    PKG_MGR="dnf"
    ;;
  *)
    echo "ERROR: Unsupported distribution ID '$DIST_ID' (${PRETTY_NAME:-unknown})." >&2
    exit 1
    ;;
esac

register_cli_tools() {
  local target="/usr/sbin/zerotier-one"
  if [ ! -x "$target" ]; then
    echo "WARNING: $target not found; skipping CLI registration." >&2
    return 0
  fi

  # Ensure symlinks exist in /usr/sbin (used by root and sudo secure_path)
  ln -sfn zerotier-one /usr/sbin/zerotier-cli
  ln -sfn zerotier-one /usr/sbin/zerotier-idtool

  # Register CLI tools in /usr/local/bin so `sudo zerotier-cli` / `sudo zerotier-idtool`
  # work from any terminal while enforcing root/sudo privileges and never touching user $HOME
  mkdir -p /usr/local/bin
  rm -f /usr/local/bin/zerotier-cli /usr/local/bin/zerotier-idtool /usr/local/bin/zerotier-one /etc/profile.d/zerotier-one.sh

  cat > /usr/local/bin/zerotier-cli <<'EOF'
#!/bin/sh
if [ "$(id -u)" -ne 0 ]; then
  echo "zerotier-cli requires root privileges. Please run with: sudo zerotier-cli $*" >&2
  exit 1
fi
exec /usr/sbin/zerotier-cli "$@"
EOF
  chmod 0755 /usr/local/bin/zerotier-cli

  cat > /usr/local/bin/zerotier-idtool <<'EOF'
#!/bin/sh
if [ "$(id -u)" -ne 0 ]; then
  echo "zerotier-idtool requires root privileges. Please run with: sudo zerotier-idtool $*" >&2
  exit 1
fi
exec /usr/sbin/zerotier-idtool "$@"
EOF
  chmod 0755 /usr/local/bin/zerotier-idtool

  # Install bash completion for zerotier-cli if bash-completion directory exists
  local comp_dir=""
  if [ -d /usr/share/bash-completion/completions ]; then
    comp_dir="/usr/share/bash-completion/completions"
  elif [ -d /etc/bash_completion.d ]; then
    comp_dir="/etc/bash_completion.d"
  fi
  if [ -n "$comp_dir" ]; then
    cat > "${comp_dir}/zerotier-cli" <<'EOF'
_get_network_ids ()
{
    if [ -d /var/lib/zerotier-one/networks.d ]; then
        COMPREPLY=($(compgen -W "$(ls -1 /var/lib/zerotier-one/networks.d 2>/dev/null | cut -c 1-16)" -- "${cur}"))
    fi
}

_zerotier_cli_completions()
{
    local cur prev
    cur="${COMP_WORDS[COMP_CWORD]}"
    prev="${COMP_WORDS[COMP_CWORD-1]}"

    case "${COMP_CWORD}" in
        1)
            COMPREPLY=($(compgen -W "info listpeers peers listnetworks join leave set get listmoons orbit deorbit" -- "${cur}"))
            ;;
        2)
            case "${prev}" in
                leave|set|get)
                    _get_network_ids
                    ;;
                *)
                    COMPREPLY=()
                    ;;
            esac
            ;;
        *)
            COMPREPLY=()
            ;;
    esac
}

complete -F _zerotier_cli_completions zerotier-cli
EOF
    chmod 0644 "${comp_dir}/zerotier-cli"
  fi

  echo "Registered CLI tools: /usr/local/bin/zerotier-cli, /usr/local/bin/zerotier-idtool (use with root/sudo)"
}

setup_virtual_nic() {
  # Persist kernel TUN/TAP driver loading across reboots
  mkdir -p /etc/modules-load.d
  printf 'tun\n' > /etc/modules-load.d/zerotier-tun.conf
  chmod 0644 /etc/modules-load.d/zerotier-tun.conf

  # Load tun kernel module if available
  if command -v modprobe >/dev/null 2>&1; then
    modprobe tun 2>/dev/null || true
  fi

  # Ensure /dev/net/tun device node exists with proper permissions
  if [ ! -e /dev/net/tun ]; then
    mkdir -p /dev/net
    if mknod /dev/net/tun c 10 200 2>/dev/null; then
      chmod 0666 /dev/net/tun 2>/dev/null || true
    else
      echo "WARNING: /dev/net/tun does not exist and mknod was not permitted (e.g. unprivileged container)." >&2
    fi
  elif [ -c /dev/net/tun ]; then
    chmod 0666 /dev/net/tun 2>/dev/null || true
  fi

  if [ -c /dev/net/tun ]; then
    echo "Virtual NIC device ready: /dev/net/tun"
  else
    echo "WARNING: /dev/net/tun is unavailable; ZeroTier virtual network interfaces require TUN/TAP support." >&2
  fi

  # Ensure system-level systemd service and TUN pre-load drop-in exist
  if [ ! -f /usr/lib/systemd/system/zerotier-one.service ] && [ -d /usr/lib/systemd/system ]; then
    cat > /usr/lib/systemd/system/zerotier-one.service <<'EOF'
[Unit]
Description=ZeroTier One
After=network-online.target network.target
Wants=network-online.target

[Service]
ExecStart=/usr/sbin/zerotier-one
Restart=always
KillMode=process

[Install]
WantedBy=multi-user.target
EOF
    chmod 0644 /usr/lib/systemd/system/zerotier-one.service
  fi

  mkdir -p /etc/systemd/system/zerotier-one.service.d
  cat > /etc/systemd/system/zerotier-one.service.d/10-tun.conf <<'EOF'
[Unit]
After=systemd-modules-load.service

[Service]
ExecStartPre=-/bin/sh -c 'command -v modprobe >/dev/null 2>&1 && modprobe tun || true'
EOF
  chmod 0644 /etc/systemd/system/zerotier-one.service.d/10-tun.conf

  # Ensure system state directory exists with root-only authtoken semantics
  mkdir -p /var/lib/zerotier-one
  chmod 0755 /var/lib/zerotier-one

  if command -v restorecon >/dev/null 2>&1; then
    restorecon -RF /var/lib/zerotier-one /usr/sbin/zerotier-one /usr/local/bin/zerotier-cli /usr/local/bin/zerotier-idtool 2>/dev/null || true
  fi
}

GPG_KEY_URL="${REPO_BASE_URL}/RPM-GPG-KEY-jvn"
TMP_KEY="$(mktemp /tmp/jvn-gpg.XXXXXX)"
trap 'rm -f "$TMP_KEY"' EXIT

echo "Importing JVN repository GPG key from ${GPG_KEY_URL} ..."
if [[ "$GPG_KEY_URL" == file://* ]]; then
  cp "${GPG_KEY_URL#file://}" "$TMP_KEY"
elif command -v curl >/dev/null 2>&1; then
  curl -fsSL "$GPG_KEY_URL" -o "$TMP_KEY"
elif command -v wget >/dev/null 2>&1; then
  wget -qO "$TMP_KEY" "$GPG_KEY_URL"
else
  echo "ERROR: Neither curl nor wget is installed." >&2
  exit 1
fi

rpm --import "$TMP_KEY"

if [ "$PKG_MGR" = "zypper" ]; then
  mkdir -p /etc/zypp/repos.d
  cat > /etc/zypp/repos.d/jvn-zerotier.repo <<EOF
[jvn-zerotier]
name=JVN ZeroTier One
enabled=1
autorefresh=1
baseurl=${REPO_BASE_URL}/${REPO_SUBPATH}/
gpgcheck=1
gpgkey=${GPG_KEY_URL}
type=rpm-md
EOF
  echo "Configured /etc/zypp/repos.d/jvn-zerotier.repo"
  zypper --non-interactive --gpg-auto-import-keys refresh jvn-zerotier
  if [ "$REPO_ONLY" -eq 0 ]; then
    zypper --non-interactive --no-refresh install -y --repo jvn-zerotier zerotier-one || zypper --non-interactive install -y zerotier-one
  fi
else
  mkdir -p /etc/yum.repos.d /etc/pki/rpm-gpg
  cp "$TMP_KEY" /etc/pki/rpm-gpg/RPM-GPG-KEY-jvn
  cat > /etc/yum.repos.d/jvn-zerotier.repo <<EOF
[jvn-zerotier]
name=JVN ZeroTier One
baseurl=${REPO_BASE_URL}/${REPO_SUBPATH}/
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-jvn
EOF
  echo "Configured /etc/yum.repos.d/jvn-zerotier.repo"
  DNF_BIN=""
  if command -v dnf >/dev/null 2>&1; then
    DNF_BIN="dnf"
  elif command -v dnf5 >/dev/null 2>&1; then
    DNF_BIN="dnf5"
  elif command -v yum >/dev/null 2>&1; then
    DNF_BIN="yum"
  elif command -v microdnf >/dev/null 2>&1; then
    DNF_BIN="microdnf"
  else
    echo "ERROR: No supported package manager (dnf, dnf5, yum, microdnf) found." >&2
    exit 1
  fi

  if [ "$DNF_BIN" = "microdnf" ]; then
    microdnf makecache -y --disablerepo='*' --enablerepo=jvn-zerotier
    if [ "$REPO_ONLY" -eq 0 ]; then
      microdnf install -y --disablerepo='*' --enablerepo=jvn-zerotier zerotier-one || microdnf install -y zerotier-one
    fi
  else
    "$DNF_BIN" makecache -y --repo jvn-zerotier
    if [ "$REPO_ONLY" -eq 0 ]; then
      "$DNF_BIN" install -y --disablerepo='*' --enablerepo=jvn-zerotier zerotier-one || "$DNF_BIN" install -y zerotier-one
    fi
  fi
fi

if [ "$REPO_ONLY" -eq 0 ]; then
  register_cli_tools
  setup_virtual_nic
  echo "zerotier-one installed successfully."
  if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
    systemctl daemon-reload || true
    systemctl enable --now zerotier-one || true
  else
    echo "Note: systemd is not running in this environment; start later with: systemctl enable --now zerotier-one"
  fi
fi
