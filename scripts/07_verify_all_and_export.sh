#!/usr/bin/env bash
# ==============================================================================
# Script: 07_verify_all_and_export.sh
# Purpose: Pre-Defense Readiness Verification & Deliverable ZIP Generator
#          Checks every item in Section 6 (Pre-Defense Checklist) and creates
#          Topic20_CyberGuard_Configs.zip containing all required evidence!
# ==============================================================================

set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Please run as root (sudo bash $0)" >&2
  exit 1
fi

EXPORT_DIR="/root/Topic20_CyberGuard_Export"
ZIP_FILE="/root/Topic20_CyberGuard_Configs.zip"

echo "======================================================================"
echo "  CYBERGUARD CORP. (Topic 20) — PRE-DEFENSE VERIFICATION"
echo "======================================================================"

echo "[1/7] SELinux Status (MUST be Enforcing):"
getenforce

echo "[2/7] Hostname & Static IP:"
hostnamectl --static
ip -4 -br addr show enp0s8

echo "[3/7] Active Services (Cockpit, SSH, Samba, Apache, Firewalld, PCP):"
for svc in cockpit.socket sshd smb httpd firewalld pmcd; do
  printf "  %-18s : %s\n" "${svc}" "$(systemctl is-active "${svc}")"
done

echo "[4/7] Storage Mounts (LVM /srv/share & RAID 1 /srv/archives):"
lsblk -f | grep -E "NAME|vg_data|md0"
mdadm --detail /dev/md0 | grep -E "State :|Active Devices :|Working Devices :"

echo "[5/7] Systemd Timers (cyberguard-backup.timer):"
systemctl list-timers --all | grep -E "NEXT|cyberguard|dnf-automatic"

echo "[6/7] Podman Containers Running:"
podman ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo "[7/7] SSH Syntax Check:"
sshd -t && echo "  sshd -t: OK"

# ------------------------------------------------------------------------------
# Generate Topic20_CyberGuard_Configs.zip (Deliverable #3)
# Required contents (Page 9):
#   - 00-cyberguard.conf
#   - .service / .timer units
#   - firewall-cmd --list-all-zones output
#   - lsblk -f output
#   - Apache website files
# ------------------------------------------------------------------------------
echo "=== Generating ${ZIP_FILE} ==="
dnf -y install zip >/dev/null 2>&1 || true

rm -rf "${EXPORT_DIR}" "${ZIP_FILE}"
mkdir -p "${EXPORT_DIR}/website" "${EXPORT_DIR}/systemd" "${EXPORT_DIR}/podman"

cp /etc/ssh/sshd_config.d/00-cyberguard.conf "${EXPORT_DIR}/"
cp /etc/systemd/system/cyberguard-backup.service "${EXPORT_DIR}/systemd/"
cp /etc/systemd/system/cyberguard-backup.timer   "${EXPORT_DIR}/systemd/"
cp /etc/containers/systemd/gitea.container       "${EXPORT_DIR}/podman/"
cp /etc/containers/systemd/portainer.container   "${EXPORT_DIR}/podman/"
cp /etc/httpd/conf.d/cyberguard-portal.conf      "${EXPORT_DIR}/"
cp -r /var/www/html/cyberguard/*                 "${EXPORT_DIR}/website/"

firewall-cmd --list-all-zones > "${EXPORT_DIR}/firewall_zones.txt"
lsblk -f                      > "${EXPORT_DIR}/lsblk_f.txt"
getenforce                    > "${EXPORT_DIR}/selinux_status.txt"
podman ps -a                  > "${EXPORT_DIR}/podman_ps.txt"

cd "${EXPORT_DIR}"
zip -r "${ZIP_FILE}" ./*

echo "======================================================================"
echo "  DONE! Config archive created at: ${ZIP_FILE}"
echo "  Copy it to Windows via WinSCP and include it in your submission!"
echo "======================================================================"
