#!/usr/bin/env bash
# ==============================================================================
# Script: 01_base_and_cockpit.sh
# Package 1 (Session 1): Virtual Infrastructure & Administration Console
# Topic 20: CyberGuard Corp. (srv-cyber · 192.168.56.40)
#
# Usage: sudo bash 01_base_and_cockpit.sh
# Cockpit Equivalent: Overview -> Hostname / Timezone -> Software Updates -> Apps
# ==============================================================================

# -e: exit immediately if any command fails
# -u: treat unset variables as an error
# -o pipefail: fail a pipeline if any command in it fails
set -euo pipefail

# Verify the script is executed as root (UID 0)
if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Please run as root (sudo bash $0)" >&2
  exit 1
fi

echo "=== [Package 1] Configuring Hostname, Timezone, Cockpit & Updates ==="

# 1. Set the static hostname to "srv-cyber" as required by Topic 20
#    Behind the scenes: updates /etc/hostname and systemd-hostnamed
#    Cockpit GUI: Overview -> Configuration -> Hostname -> Edit
hostnamectl set-hostname srv-cyber

# 2. Set the system timezone to Africa/Tunis
#    Behind the scenes: creates symlink /etc/localtime -> /usr/share/zoneinfo/Africa/Tunis
#    Cockpit GUI: Overview -> Configuration -> System Time
timedatectl set-timezone Africa/Tunis

# 3. Ensure chronyd (NTP time sync) is enabled and running so logs & Kerberos/TLS match
systemctl enable --now chronyd

# 4. Update all installed OS packages to latest security/bugfix versions
#    Cockpit GUI: Software Updates -> Install All Updates
dnf -y update

# 5. Install Cockpit and ALL required modules from Package 1:
#    - cockpit: core web console on port 9090
#    - cockpit-storaged: Storage module (LVM, RAID, mounts)
#    - cockpit-podman: Podman Containers module
#    - cockpit-pcp: Performance Co-Pilot (Metrics & History)
#    - cockpit-sosreport: Diagnostic sos report generator (Package 5)
#    - cockpit-files: File browser module (if available in Rocky 9/10 repos)
dnf -y install cockpit cockpit-storaged cockpit-podman cockpit-pcp cockpit-sosreport
dnf -y install cockpit-files || echo "[INFO] cockpit-files not in repo; install via EPEL if needed."

# 6. Install useful CLI admin & diagnostic utilities
dnf -y install policycoreutils-python-utils vim tar tree

# 7. Enable and start cockpit.socket so Cockpit listens on TCP port 9090
#    Note: Cockpit uses socket activation — it only spawns the web process when
#    someone connects to port 9090, saving RAM when idle!
systemctl enable --now cockpit.socket

# 8. Verify SELinux is in Enforcing mode (MANDATORY RULE)
echo "[CHECK] SELinux status: $(getenforce)"
echo "[CHECK] Hostname: $(hostname)"
echo "[CHECK] Timezone: $(timedatectl show --property=Timezone --value)"
echo "=== [Package 1 Complete] Take VirtualBox Snapshot 'Base_S1' now! ==="
