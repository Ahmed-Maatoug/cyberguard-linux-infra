#!/usr/bin/env bash
# ==============================================================================
# Script: 04_network_fw_ssh_selinux.sh
# Package 4 (Session 4): Static IP, Firewalld Least-Privilege, Hardened SSH, SELinux
# Topic 20: CyberGuard Corp. (srv-cyber · 192.168.56.40/24 on enp0s8)
# ==============================================================================

set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Please run as root (sudo bash $0)" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=== [Package 4] Configuring Static IP, Firewalld Zones, SSH Hardening & SELinux ==="

# ------------------------------------------------------------------------------
# 1. Assign Static IP 192.168.56.40/24 to Host-Only adapter (enp0s8)
#    Cockpit GUI: Networking -> enp0s8 -> IPv4 -> Manual -> 192.168.56.40/24
# ------------------------------------------------------------------------------
# Find the NetworkManager connection name bound to enp0s8
CON_NAME=$(nmcli -t -f NAME,DEVICE con show | awk -F: '$2=="enp0s8"{print $1}' | head -n1)
if [[ -z "${CON_NAME}" ]]; then
  # Create connection if enp0s8 has no profile yet
  nmcli con add type ethernet ifname enp0s8 con-name enp0s8 ipv4.method manual ipv4.addresses 192.168.56.40/24
  CON_NAME="enp0s8"
else
  nmcli con mod "${CON_NAME}" ipv4.method manual ipv4.addresses 192.168.56.40/24 ipv4.never-default yes
fi

# Bind enp0s8 to the firewalld "internal" zone and enp0s3 (NAT) to "public" zone
nmcli con mod "${CON_NAME}" connection.zone internal
nmcli con up "${CON_NAME}"

# ------------------------------------------------------------------------------
# 2. Configure firewalld following Principle of Least Privilege
# ------------------------------------------------------------------------------
systemctl enable --now firewalld

# Assign interfaces to zones permanently
firewall-cmd --permanent --zone=internal --change-interface=enp0s8
firewall-cmd --permanent --zone=public   --change-interface=enp0s3

# INTERNAL zone (192.168.56.0/24): admin + internal business services only
firewall-cmd --permanent --zone=internal --add-service=ssh
firewall-cmd --permanent --zone=internal --add-service=cockpit
firewall-cmd --permanent --zone=internal --add-service=samba
firewall-cmd --permanent --zone=internal --add-service=http
firewall-cmd --permanent --zone=internal --add-service=https
# Podman container ports: Gitea (3000/tcp, 2222/tcp) & Portainer (9443/tcp)
firewall-cmd --permanent --zone=internal --add-port=3000/tcp
firewall-cmd --permanent --zone=internal --add-port=2222/tcp
firewall-cmd --permanent --zone=internal --add-port=9443/tcp

# PUBLIC zone (enp0s3 NAT): strict minimum — HTTP & HTTPS showcase website ONLY!
# Ensure Cockpit, SSH, and Samba are REMOVED from public zone
firewall-cmd --permanent --zone=public --remove-service=cockpit || true
firewall-cmd --permanent --zone=public --remove-service=ssh     || true
firewall-cmd --permanent --zone=public --remove-service=samba   || true
firewall-cmd --permanent --zone=public --remove-service=dhcpv6-client || true
firewall-cmd --permanent --zone=public --add-service=http
firewall-cmd --permanent --zone=public --add-service=https

# Reload firewalld so changes take effect immediately
firewall-cmd --reload

# ------------------------------------------------------------------------------
# 3. Harden SSH via drop-in file /etc/ssh/sshd_config.d/00-cyberguard.conf
# ------------------------------------------------------------------------------
cp "${SCRIPT_DIR}/../configs/00-cyberguard.conf" /etc/ssh/sshd_config.d/00-cyberguard.conf
chmod 600 /etc/ssh/sshd_config.d/00-cyberguard.conf

# Syntax check BEFORE restarting sshd (prevents locking yourself out!)
sshd -t
systemctl restart sshd

# ------------------------------------------------------------------------------
# 4. Verify SELinux is Enforcing (MANDATORY)
# ------------------------------------------------------------------------------
if [[ "$(getenforce)" != "Enforcing" ]]; then
  echo "[WARNING] SELinux was not Enforcing! Setting Enforcing now..."
  setenforce 1
  sed -i 's/^SELINUX=.*/SELINUX=enforcing/' /etc/selinux/config
fi

echo "[CHECK] Firewall zones:"
firewall-cmd --list-all-zones | grep -E "^(internal|public)|interfaces:|services:|ports:"
echo "=== [Package 4 Complete] Take VirtualBox Snapshot 'Security_S4' now! ==="
