#!/usr/bin/env bash
# ==============================================================================
# Script: 03_lvm_raid_samba.sh
# Package 3 (Session 3): LVM Storage, RAID 1 Fault Tolerance, and Samba Share
# Topic 20: CyberGuard Corp. (Share: Audits -> strictly restricted to @analysts)
#
# Usage: sudo bash 03_lvm_raid_samba.sh <LVM_DISK> <RAID_DISK1> <RAID_DISK2>
# Example: sudo bash 03_lvm_raid_samba.sh /dev/sdb /dev/sdc /dev/sdd
#
# WARNING: This formats the 3 specified extra VirtualBox disks!
#          Verify disk names first with: lsblk -f
# ==============================================================================

set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Please run as root (sudo bash $0 <LVM_DISK> <RAID1> <RAID2>)" >&2
  exit 1
fi

if [[ "$#" -ne 3 ]]; then
  echo "Usage: sudo bash $0 <LVM_DISK> <RAID_DISK1> <RAID_DISK2>"
  echo "Run 'lsblk' to check your VirtualBox disk names (e.g. /dev/sdb /dev/sdc /dev/sdd)."
  exit 1
fi

LVM_DISK="$1"
RAID_DISK1="$2"
RAID_DISK2="$3"

# Safety guard: never touch /dev/sda (system OS disk)
for d in "${LVM_DISK}" "${RAID_DISK1}" "${RAID_DISK2}"; do
  if [[ "${d}" == "/dev/sda" ]] || [[ ! -b "${d}" ]]; then
    echo "[ERROR] Invalid or protected block device: ${d}" >&2
    exit 1
  fi
done

echo "=== [Package 3] Configuring LVM, RAID 1, and Samba Share 'Audits' ==="

# Install LVM2, mdadm (RAID), and Samba packages
dnf -y install lvm2 mdadm samba samba-common

# ------------------------------------------------------------------------------
# PART A: LVM (vg_data / lv_share formatted in XFS on /srv/share)
# ------------------------------------------------------------------------------
# 1. Initialize the physical disk as an LVM Physical Volume (PV)
pvcreate "${LVM_DISK}"

# 2. Create the Volume Group named "vg_data"
vgcreate vg_data "${LVM_DISK}"

# 3. Create a 4G Logical Volume named "lv_share" (leaving free space in vg_data
#    so we can demonstrate a LIVE ONLINE EXTENSION during the defense!)
lvcreate -L 4G -n lv_share vg_data

# 4. Format the Logical Volume with the XFS filesystem
mkfs.xfs /dev/vg_data/lv_share

# 5. Create mount point and add persistent entry to /etc/fstab using UUID
mkdir -p /srv/share
LVM_UUID=$(blkid -s UUID -o value /dev/vg_data/lv_share)
grep -q "${LVM_UUID}" /etc/fstab || echo "UUID=${LVM_UUID} /srv/share xfs defaults 0 0" >> /etc/fstab
mount -a

# ------------------------------------------------------------------------------
# PART B: RAID 1 Mirror (md0 on /srv/archives)
# ------------------------------------------------------------------------------
# 1. Create software RAID 1 mirror (/dev/md0) using 2 identical virtual disks
#    --level=1: mirroring (fault tolerance: survives 1 disk failure)
#    --raid-devices=2: two active member disks
mdadm --create /dev/md0 --level=1 --raid-devices=2 --run "${RAID_DISK1}" "${RAID_DISK2}"

# 2. Format /dev/md0 in XFS and persist RAID configuration in /etc/mdadm.conf
mkfs.xfs /dev/md0
mdadm --detail --scan > /etc/mdadm.conf

# 3. Mount /dev/md0 persistently at /srv/archives via /etc/fstab
mkdir -p /srv/archives
RAID_UUID=$(blkid -s UUID -o value /dev/md0)
grep -q "${RAID_UUID}" /etc/fstab || echo "UUID=${RAID_UUID} /srv/archives xfs defaults 0 0" >> /etc/fstab
mount -a

# Reload systemd so it recognizes new fstab entries cleanly
systemctl daemon-reload

# ------------------------------------------------------------------------------
# PART C: Samba Network Share "Audits" (Strictly restricted to @analysts)
# ------------------------------------------------------------------------------
# 1. Create the shared folder inside the LVM mount (/srv/share/Audits)
mkdir -p /srv/share/Audits
chown hassen:analysts /srv/share/Audits
chmod 2770 /srv/share/Audits

# 2. Apply SELinux file context "samba_share_t" persistently using semanage
#    (NEVER disable SELinux! This labels the folder so smbd is allowed to serve it.)
semanage fcontext -a -t samba_share_t "/srv/share/Audits(/.*)?" || \
  semanage fcontext -m -t samba_share_t "/srv/share/Audits(/.*)?"
restorecon -Rv /srv/share/Audits

# 3. Deploy Samba configuration from our commented snippet
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cp "${SCRIPT_DIR}/../configs/smb.conf.snippet" /etc/samba/smb.conf

# 4. Validate Samba syntax with testparm
testparm -s

# 5. Create Samba passwords for our users (needed for Windows File Explorer login)
#    -s: silent, -a: add user to Samba's tdbsam database
printf "Cyber@2026!\nCyber@2026!\n"   | smbpasswd -s -a hassen
printf "Analyst@2026!\nAnalyst@2026!\n" | smbpasswd -s -a yasmine
printf "Support@2026!\nSupport@2026!\n" | smbpasswd -s -a bassem

# 6. Enable and start Samba daemon (smb) at boot
systemctl enable --now smb

echo "=== [Package 3 Complete] ==="
echo "Tip for Live LVM Extension Demo: lvextend -r -L +1G /dev/vg_data/lv_share"
