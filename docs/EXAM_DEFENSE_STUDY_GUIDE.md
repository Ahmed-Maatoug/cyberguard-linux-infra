# Exam Defense & Mastery Study Guide — Topic 20 (CyberGuard Corp.)

This guide teaches you **every concept**, **every GUI-to-CLI mapping**, and **every likely jury question** so you can explain the system effortlessly and score **20/20**.

---

## Part 1: Step-by-Step Understanding (Packages 1 to 6 + Bonus)

### Package 1: VirtualBox, Rocky Linux & Cockpit
- **2 NICs Why?**
  - `enp0s3` (**NAT**): Gives the VM outbound Internet to download updates (`dnf`) and container images (`podman pull`), while hiding it behind VirtualBox's NAT router.
  - `enp0s8` (**Host-Only**, `192.168.56.40/24`): Isolated private LAN between your Windows host and the VM so you can safely access Cockpit, SSH, Samba, and Web apps.
- **Cockpit (`:9090`):** Uses **systemd socket activation** (`cockpit.socket`). It uses 0 MB RAM until someone connects to port 9090, then `cockpit-ws` spawns on demand.
- **3 VirtualBox Snapshots:** `Base_S1` (after Pkg 1), `Security_S4` (after Pkg 4), `Final_Delivery` (after full reboot test).

### Package 2: Users, Groups, Permissions & SSH Keys
- **Accounts:** `hassen` (`wheel`, `analysts`), `yasmine` (`analysts`), `bassem` (`support`), `ext.auditor` (expires in 30 days via `chage -E`).
- **770 & SGID (`2770`):**
  - `7` (Owner `rwx`), `7` (Group `rwx`), `0` (Others `---` = strict isolation!).
  - The leading `2` (SGID) ensures any new file created inside `/srv/cyberguard/analysts` automatically inherits group `analysts`.
- **SSH Keys:** Asymmetric cryptography (Ed25519). Your Windows machine holds the **private key** (`id_ed25519`), and the server holds the **public key** in `~/.ssh/authorized_keys` (`chmod 700 ~/.ssh`, `chmod 600 authorized_keys`).

### Package 3: LVM, RAID 1 & Samba
- **LVM (Logical Volume Manager):**
  - Hierarchy: **Physical Volume (`pvcreate /dev/sdb`) -> Volume Group (`vgcreate vg_data`) -> Logical Volume (`lvcreate -L 4G -n lv_share vg_data`)**.
  - **Why XFS?** Default in Rocky Linux; supports **online extension** (`lvextend -r -L +1G /dev/vg_data/lv_share`, which runs `xfs_growfs` without unmounting!). Note: XFS cannot be shrunk online.
- **RAID 1 (`mdadm`):**
  - Mirroring across 2 disks (`/dev/sdc` + `/dev/sdd` -> `/dev/md0` mounted at `/srv/archives`).
  - Survives 1 full disk failure (`[U_]`), continues serving data in degraded mode, and rebuilds automatically when a new disk is added (`mdadm --add`).
- **Samba (`Audits`):**
  - Restricted with `valid users = @analysts` in `/etc/samba/smb.conf`.
  - Requires dedicated Samba password (`smbpasswd -a`) AND SELinux context `samba_share_t` (`semanage fcontext` + `restorecon`).

### Package 4: Networking, Firewalld, Zenmap, SSH Hardening & SELinux
- **Firewalld Least Privilege:**
  - `internal` zone (`enp0s8`, `192.168.56.0/24`): allows `ssh`, `cockpit`, `samba`, `http`, `https`, `3000/tcp`, `2222/tcp`, `9443/tcp`.
  - `public` zone (`enp0s3`): ONLY `http` & `https`. Cockpit and Samba are **removed**.
- **SSH Drop-in (`/etc/ssh/sshd_config.d/00-cyberguard.conf`):**
  - `00-` ensures it is read first. `PermitRootLogin no` + `PasswordAuthentication no`.
  - Always run `sshd -t` before `systemctl restart sshd` to avoid syntax lockouts.
- **SELinux (`Enforcing`):** Mandatory Access Control (MAC). Even if `root` is compromised, processes are confined to their domains (`httpd_t`, `smbd_t`, `container_t`).

### Package 5: Apache, Auto-Updates, systemd Timer, PCP & `sos report`
- **Apache (`httpd` + `mod_ssl`):** Serves `/var/www/html/cyberguard` on port 80 and HTTPS port 443 with a self-signed TLS cert + `ProxyPass /gitea/ http://127.0.0.1:3000/` (**+1 Bonus**). Requires `setsebool -P httpd_can_network_connect 1`.
- **systemd Timer:** `cyberguard-backup.timer` triggers `cyberguard-backup.service` (`Type=oneshot`) daily at 02:00 AM, saving a `.tar.gz` to `/srv/archives/` (RAID 1). `Persistent=true` catches up missed runs after power-off.
- **PCP (`pmcd` + `pmlogger`):** Records historical CPU/RAM/Disk metrics visible in Cockpit Metrics & History.

### Package 6: Podman Containers & Quadlets (+1 Bonus Portainer)
- **Why Podman over Docker?** Daemonless, rootless-capable, native to RHEL/Rocky, integrates directly with `systemd` via **Quadlets** (`/etc/containers/systemd/*.container`).
- **Persistence:** Volumes mounted with `:Z` (e.g., `/srv/containers/gitea:/data:Z`) automatically apply SELinux `container_file_t` so data survives container restarts & VM reboots.

---

## Part 2: Cockpit GUI vs Behind-the-Scenes CLI Cheat Sheet

| Task | Cockpit GUI Path | Equivalent Linux CLI Command |
| :--- | :--- | :--- |
| Hostname / Timezone | Overview -> Configuration | `hostnamectl set-hostname srv-cyber` / `timedatectl set-timezone Africa/Tunis` |
| Users & Expiration | Accounts -> Create / Edit | `useradd -m -G analysts yasmine` / `chage -E YYYY-MM-DD ext.auditor` |
| Static IP | Networking -> `enp0s8` -> IPv4 | `nmcli con mod enp0s8 ipv4.method manual ipv4.addresses 192.168.56.40/24` |
| Firewall | Networking -> Firewall | `firewall-cmd --permanent --zone=internal --add-service=samba && firewall-cmd --reload` |
| LVM Extend | Storage -> `vg_data` -> `lv_share` -> Grow | `lvextend -r -L +1G /dev/vg_data/lv_share` |
| RAID 1 Status | Storage -> MDRAID Devices | `cat /proc/mdstat` / `mdadm --detail /dev/md0` |
| Logs | Logs (filter by service/priority) | `journalctl -u cyberguard-backup.service -n 50` |
| Timers | Services -> Timers | `systemctl list-timers --all` |
| Podman Containers | Podman Containers | `podman ps -a` / `systemctl status gitea.service` |

---

## Part 3: Defense Day Script (15–20 Minutes)

### 1. Concise Presentation (5 min)
1. **Context:** "We deployed the infrastructure for **CyberGuard Corp.** (Topic 20), an IT Consulting & Security Audit firm, on Rocky Linux (`srv-cyber`, `192.168.56.40`)."
2. **Architecture:** Explain the 2 NICs (NAT vs Host-Only), strict RBAC (`analysts` vs `support`), LVM XFS (`/srv/share`) + RAID 1 (`/srv/archives`), and least-privilege `firewalld` zones.
3. **Container & Bonus Choices:** "We deployed **Gitea** for audit scripts and **Portainer CE** (+1 bonus) via Podman Quadlets, behind an **Apache HTTPS Reverse Proxy** (+1 bonus) with SELinux strictly `Enforcing`."

### 2. Live Demo Checklist (10 min)
1. **Full VM Reboot** (`sudo reboot`), wait ~20s, log into Cockpit (`https://192.168.56.40:9090`).
2. **Security Checks:** Show `getenforce` (`Enforcing`), `sshd -t`, and from Windows show `ssh root@192.168.56.40` fails (`Permission denied (publickey)`) while `ssh hassen@192.168.56.40` succeeds via key.
3. **Samba Test:** Open `\\192.168.56.40\Audits` from Windows Explorer as `yasmine` (succeeds, create file) and show `bassem` is denied.
4. **Apache + Timer:** Open `https://192.168.56.40`, show `systemctl list-timers`, and `ls -lh /srv/archives/`.
5. **Podman Persistence:** Run `podman ps`, open `https://192.168.56.40/gitea/` and show your test repo survived the reboot!

---

## Part 4: 20+ Likely Jury "Behind the Scenes" Questions & Answers

1. **Q: Why did you name the SSH file `00-cyberguard.conf` instead of `99-cyberguard.conf`?**  
   *A:* OpenSSH applies the **first** matching directive it reads in `/etc/ssh/sshd_config.d/`. Prefixing with `00-` ensures our strict rules (`PermitRootLogin no`, `PasswordAuthentication no`) override any later vendor defaults like `50-redhat.conf`.
2. **Q: What happens if you run `systemctl restart sshd` with a typo in the config?**  
   *A:* `sshd` fails to restart. Running `sshd -t` first validates syntax safely before restarting.
3. **Q: Why does Cockpit use `cockpit.socket` instead of `cockpit.service`?**  
   *A:* Socket activation: `systemd` listens on port 9090 and only starts `cockpit-ws` when a user connects, saving memory.
4. **Q: What is the difference between `chmod 770` and `chmod 2770`?**  
   *A:* `2770` sets the **SGID** bit on the directory so newly created files automatically inherit the directory's group instead of the creator's primary group.
5. **Q: Why did you use `xfs` on LVM, and can you shrink an XFS volume?**  
   *A:* XFS is Rocky Linux's default high-performance filesystem and supports live online extension (`xfs_growfs` via `lvextend -r`). However, XFS **cannot** be shrunk; only `ext4` supports offline shrinking.
6. **Q: What is the `:Z` at the end of `-v /srv/containers/gitea:/data:Z`?**  
   *A:* It tells Podman to relabel the host directory with a private SELinux `container_file_t` context so the container can write to it without disabling SELinux.
7. **Q: Why did Apache reverse proxy need `setsebool -P httpd_can_network_connect 1`?**  
   *A:* By default in SELinux `Enforcing` mode, `httpd` is blocked from opening outbound TCP connections (even to `127.0.0.1:3000`). That boolean persistently (`-P`) allows it.
8. **Q: How do your Podman containers survive a reboot?**  
   *A:* Through **Podman Quadlets** in `/etc/containers/systemd/*.container`. On boot, `systemd` generates `gitea.service` and `portainer.service` and starts them automatically.
9. **Q: What does `Persistent=true` do in `cyberguard-backup.timer`?**  
   *A:* If the VM was turned off when the 02:00 AM trigger was due, `systemd` runs the missed backup immediately after the next boot.
10. **Q: Why is `map to guest = Never` important in Samba?**  
    *A:* It prevents unauthenticated Windows users from falling back to a guest account, enforcing strict `@analysts` authentication.


---

## Part 5: Plain-English Glossary & Simple Analogies (For Exam Day)

- **Podman (Containers):** Think of a container like a **shipping container** for an app. Instead of installing Gitea directly onto Rocky Linux (where it could conflict with other files), Podman runs Gitea inside its own isolated box with everything it needs.
- **Gitea (`:3000` or `/gitea/`):** A **private, self-hosted GitHub** for CyberGuard Corp. Our security analysts use it to store penetration-testing scripts and audit report templates internally without uploading them to the public internet.
- **Portainer CE (`:9443`):** A **visual control panel** (web dashboard) for Podman containers. You can see which containers are running, their logs, CPU/RAM usage, and restart them with a click — we installed it alongside Cockpit Podman for **+1 Bonus Point**.
- **Quadlets (`/etc/containers/systemd/*.container`):** Simple config files that tell `systemd` to **automatically start Gitea and Portainer every time the VM reboots**.
- **SSH / `sshd`:** Encrypted remote terminal (`ssh` is the client on Windows; `sshd` is the server daemon on Rocky Linux).
- **SELinux (`Enforcing`):** A kernel-level bodyguard that confines each service (Apache, Samba, Podman) so even if one is hacked, it cannot touch other files.
- **LVM (`vg_data/lv_share`):** Virtualized disk space so `/srv/share` can be **grown live** (`lvextend -r`) without downtime.
- **RAID 1 (`/dev/md0`):** Mirrors `/srv/archives` across 2 disks so **1 disk can fail completely** with zero data loss.
- **`systemd` Timer:** Runs `cyberguard-backup.service` automatically every day at 02:00 AM, saving a `.tar.gz` backup onto RAID 1.
