#!/usr/bin/env bash
# ==============================================================================
# Script: 06_podman_gitea_portainer.sh
# Package 6 (Session 6): Podman Containers (Gitea + Portainer CE +1 Bonus)
# Topic 20: CyberGuard Corp. (srv-cyber · 192.168.56.40)
#
# Uses Podman Quadlets (/etc/containers/systemd/*.container) — the native
# Rocky Linux 9/10 mechanism that turns container definitions into systemd
# services so containers start automatically on every VM reboot!
# ==============================================================================

set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Please run as root (sudo bash $0)" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=== [Package 6] Deploying Persistent Podman Containers (Gitea + Portainer CE) ==="

# 1. Install Podman (if not already installed with cockpit-podman)
dnf -y install podman

# 2. Enable the Podman API socket (required by Cockpit Podman & Portainer CE)
systemctl enable --now podman.socket

# 3. Create host directories for persistent container volumes
mkdir -p /srv/containers/gitea
mkdir -p /srv/containers/portainer

# 4. Pre-pull container images so first start is fast and reliable
podman pull docker.io/gitea/gitea:latest
podman pull docker.io/portainer/portainer-ce:latest

# 5. Copy Podman Quadlet unit files into /etc/containers/systemd/
mkdir -p /etc/containers/systemd
cp "${SCRIPT_DIR}/../configs/gitea.container"     /etc/containers/systemd/gitea.container
cp "${SCRIPT_DIR}/../configs/portainer.container" /etc/containers/systemd/portainer.container

# 6. Reload systemd so the Quadlet generator creates gitea.service & portainer.service
systemctl daemon-reload

# 7. Start both generated systemd container services (automatically enabled on boot!)
systemctl start gitea.service
systemctl start portainer.service

# 8. Verify both containers are running
podman ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo "=== [Package 6 Complete] ==="
echo "Gitea UI:     http://192.168.56.40:3000  (or https://192.168.56.40/gitea/)"
echo "Portainer UI: https://192.168.56.40:9443"
echo "Take VirtualBox Snapshot 'Final_Delivery' AFTER testing a full VM reboot!"
