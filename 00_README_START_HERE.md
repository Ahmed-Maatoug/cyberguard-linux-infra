# Topic 20 — CyberGuard Corp. (`srv-cyber` · `192.168.56.40`)

**Complete Capstone Project Kit (Packages 1–6 + +2 Bonus Points)**  
*Module: System Administration — A Modern, Interface-Based Approach (École Polytechnique de Sousse)*

---

## 📁 Project Structure

```text
Topic20_CyberGuard/
├── 00_README_START_HERE.md              <-- You are here
├── configs/                             <-- Line-by-line commented system configs
│   ├── 00-cyberguard.conf               <-- SSH hardening drop-in
│   ├── smb.conf.snippet                 <-- Samba "Audits" share (@analysts only)
│   ├── cyberguard-portal.conf           <-- Apache HTTP + HTTPS Reverse Proxy (+1 Bonus)
│   ├── cyberguard-backup.service        <-- systemd backup service (to RAID 1)
│   ├── cyberguard-backup.timer          <-- systemd daily timer (02:00 AM)
│   ├── gitea.container                  <-- Podman Quadlet for Gitea (auto-boot)
│   └── portainer.container              <-- Podman Quadlet for Portainer CE (+1 Bonus)
├── scripts/                             <-- Heavily commented deployment scripts
│   ├── 01_base_and_cockpit.sh           <-- Package 1: Hostname, Timezone, Cockpit
│   ├── 02_users_groups_ssh.sh           <-- Package 2: Accounts, 770 dirs, SSH keys
│   ├── 03_lvm_raid_samba.sh             <-- Package 3: LVM XFS, RAID 1, Samba
│   ├── 04_network_fw_ssh_selinux.sh     <-- Package 4: Static IP, Firewalld, SSH, SELinux
│   ├── 05_apache_systemd_pcp.sh         <-- Package 5: Apache, TLS, Timer, PCP
│   ├── 06_podman_gitea_portainer.sh     <-- Package 6: Gitea + Portainer CE containers
│   └── 07_verify_all_and_export.sh      <-- Pre-defense check & Configs ZIP builder
├── website/                             <-- Custom CyberGuard Corp. Apache Portal
│   ├── index.html
│   └── styles.css
└── docs/
    ├── OPERATIONS_REPORT_TEMPLATE.md    <-- Complete 8-12 page PDF report template
    └── EXAM_DEFENSE_STUDY_GUIDE.md      <-- Step-by-step guide + 25+ Jury Q&A
```

---

## 🚀 Quickstart: Building the VM in VirtualBox 7.2

1. **Create the VM in Oracle VirtualBox 7.2:**
   - **OS:** Rocky Linux 10 (or Rocky Linux 9 if your CPU lacks `x86-64-v3`), **Minimal Install** (no GUI desktop).
   - **CPU / RAM:** 2 vCPUs, 2–4 GB RAM (use 4 GB if possible for Gitea + Portainer).
   - **System Disk:** 20 GB dynamically allocated (`/dev/sda`).
   - **Network Adapter 1 (`enp0s3`):** **NAT** (Internet access for `dnf` & `podman pull`).
   - **Network Adapter 2 (`enp0s8`):** **Host-Only Adapter** (`192.168.56.0/24`).
   - **Extra Virtual Disks (Package 3):**
     - `disk_lvm.vdi` — 8 GB (for LVM `vg_data/lv_share` -> `/dev/sdb`)
     - `disk_raid1_a.vdi` — 3 GB (for RAID 1 `md0` -> `/dev/sdc`)
     - `disk_raid1_b.vdi` — 3 GB (for RAID 1 `md0` -> `/dev/sdd`)

2. **Transfer this folder (`Topic20_CyberGuard`) to the VM:**
   - Before disabling SSH password login in Script 04, copy the folder via `scp` or **WinSCP** using `root` (or your initial user):
     ```powershell
     scp -r Topic20_CyberGuard root@<NAT_OR_HOSTONLY_IP>:/root/
     ```

3. **Run the scripts in order (reading the comments as you go!):**
   ```bash
   cd /root/Topic20_CyberGuard/scripts
   bash 01_base_and_cockpit.sh
   # --> Take VirtualBox Snapshot: Base_S1

   bash 02_users_groups_ssh.sh
   # --> Generate SSH key on Windows (ssh-keygen -t ed25519) & add .pub to Cockpit/authorized_keys

   lsblk   # Verify extra disks are /dev/sdb, /dev/sdc, /dev/sdd!
   bash 03_lvm_raid_samba.sh /dev/sdb /dev/sdc /dev/sdd

   # --> BEFORE running Script 04, run a "BEFORE" Zenmap scan from Windows!
   bash 04_network_fw_ssh_selinux.sh
   # --> Run an "AFTER" Zenmap scan from Windows against 192.168.56.40!
   # --> Take VirtualBox Snapshot: Security_S4

   bash 05_apache_systemd_pcp.sh
   bash 06_podman_gitea_portainer.sh

   # --> Reboot the VM to verify 100% persistence!
   reboot
   ```

4. **Post-Reboot Verification & Deliverable ZIP:**
   ```bash
   bash /root/Topic20_CyberGuard/scripts/07_verify_all_and_export.sh
   # --> Generates /root/Topic20_CyberGuard_Configs.zip
   # --> Take VirtualBox Snapshot: Final_Delivery
   ```
