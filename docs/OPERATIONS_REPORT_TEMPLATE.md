# Operations Report — Topic 20: CyberGuard Corp.

> **Instructions:** Export this Markdown document to PDF (8 to 12 pages maximum) after inserting your own VM screenshots (Cockpit, WinSCP, Windows Explorer, Zenmap Before/After, Terminal outputs).

---

## 1. Cover Page

- **Institution:** École Polytechnique de Sousse — Computer Engineering
- **Module:** System Administration — A Modern, Interface-Based Approach
- **Lecturer:** Dr Wyssem FATHALLAH
- **Academic Year:** 2026–2027
- **Topic:** Topic 20 — "CyberGuard" Corp. — IT Consulting & Audit
- **Team Members:** *[Your Name 1]* & *[Your Name 2]*
- **Server Hostname:** `srv-cyber`
- **Static IP Address:** `192.168.56.40/24` (Host-Only `enp0s8`)

---

## 2. Network & Storage Architecture

```mermaid
flowchart TB
    WIN["Windows Host\n(Terminal, WinSCP, Zenmap, Browser)"]
    NAT["NAT Network\n(enp0s3 - Public Zone)\nHTTP/HTTPS Only"]
    HOSTONLY["Host-Only Network 192.168.56.0/24\n(enp0s8 - Internal Zone)\nIP: 192.168.56.40"]

    subgraph VM["Rocky Linux VM: srv-cyber (SELinux: Enforcing)"]
        FW["firewalld\n(Least Privilege Zones)"]
        COCKPIT["Cockpit :9090\n(+Files, Storage, Podman, PCP)"]
        APACHE["Apache httpd\n:80 HTTP & :443 HTTPS Proxy"]
        SAMBA["Samba SMB3 :445\nShare: Audits (@analysts)"]
        PODMAN["Podman + Quadlets\nGitea (:3000) & Portainer (:9443)"]
        LVM["LVM: vg_data/lv_share (XFS)\n/srv/share (8GB disk)"]
        RAID["RAID 1: /dev/md0 (XFS)\n/srv/archives (2x 3GB disks)"]
    end

    WIN -->|Host-Only| HOSTONLY
    HOSTONLY --> FW
    NAT --> FW
    FW --> COCKPIT
    FW --> APACHE
    FW --> SAMBA
    FW --> PODMAN
    APACHE -->|Reverse Proxy /gitea/| PODMAN
    SAMBA --> LVM
    APACHE -->|systemd daily timer| RAID
```

---

## 3. Identities, Groups, Policies & Access Test Matrix

### 3.1 Accounts & Password Policy Table

| Username | Primary / Supplementary Groups | Role | Password Policy | Account Expiration |
| :--- | :--- | :--- | :--- | :--- |
| `hassen` | `wheel`, `analysts`, `cyberguard` | Delegated Admin (`sudo` + Cockpit) | Max 90 days, 7-day warn | Never |
| `yasmine` | `analysts`, `cyberguard` | Security Analyst | Max 90 days, 7-day warn | Never |
| `bassem` | `support`, `cyberguard` | IT Support | Max 90 days, 7-day warn | Never |
| `ext.auditor` | `analysts` | External Guest Auditor | Max 90 days, 7-day warn | +30 days (`chage -E`) |

### 3.2 Access Test Matrix (Minimum 6 Cases)

| # | Actor | Target Resource / Action | Expected | Observed Result & Evidence |
| :--- | :--- | :--- | :--- | :--- |
| 1 | `hassen` | `sudo dnf status` / Cockpit Admin | **ALLOWED** | Member of `wheel`; logged in `journalctl` |
| 2 | `yasmine` | Read/Write `/srv/cyberguard/analysts` | **ALLOWED** | Group `analysts` (`2770` SGID) |
| 3 | `bassem` | Read `/srv/cyberguard/analysts` | **DENIED** | `Permission denied` (not in `analysts`) |
| 4 | `yasmine` | Windows Explorer `\\192.168.56.40\Audits` | **ALLOWED** | `valid users = @analysts`; R/W verified |
| 5 | `bassem` | Windows Explorer `\\192.168.56.40\Audits` | **DENIED** | Access denied by Samba (`log.%m`) |
| 6 | `root` | `ssh root@192.168.56.40` | **DENIED** | `PermitRootLogin no` -> `Permission denied (publickey)` |
| 7 | `hassen` | SSH with password (no key) | **DENIED** | `PasswordAuthentication no` -> `Permission denied (publickey)` |
| 8 | `hassen` | SSH & WinSCP with Ed25519 key | **ALLOWED** | Authenticated via `~/.ssh/authorized_keys` |

*[Insert screenshots of Cockpit Accounts, WinSCP SFTP, and terminal `Permission denied` tests here.]*

---

## 4. Storage Evidence (LVM, RAID 1 & Samba)

### 4.1 Live Online LVM Extension (`vg_data/lv_share`)
- Initial size: `4.0 GiB` mounted at `/srv/share` (XFS).
- Executed online extension without unmounting:
  ```bash
  lvextend -r -L +1G /dev/vg_data/lv_share
  df -hT /srv/share
  ```
- *[Insert before/after `df -hT` and Cockpit Storage screenshot.]*

### 4.2 RAID 1 Failure & Rebuild Test (`/dev/md0` on `/srv/archives`)
1. Simulated disk failure: `mdadm /dev/md0 --fail /dev/sdd && mdadm /dev/md0 --remove /dev/sdd`
2. Verified degraded mode (`[U_]`) — `/srv/archives` remained readable & writable with zero data loss!
3. Re-added healthy disk & verified rebuild: `mdadm /dev/md0 --add /dev/sdd` -> `State : clean, degraded, recovering` -> `clean` (`[UU]`).
- *[Insert `mdadm --detail /dev/md0` and Cockpit Storage RAID screenshot.]*

### 4.3 Samba Share (`Audits`) & SELinux
- Path: `/srv/share/Audits` with SELinux context `samba_share_t` (`semanage fcontext` + `restorecon`).
- *[Insert Windows File Explorer screenshot showing `\\192.168.56.40\Audits` working for `yasmine` and denied for `bassem`.]*

---

## 5. Security Report (Zenmap, Firewalld, SSH & SELinux)

### 5.1 Before / After Zenmap Audit
- **Before Hardening:** Default services exposed on all interfaces.
- **After Hardening (`192.168.56.40` from Windows Host):**
  - Open ports on `internal` zone: `22/tcp` (SSH key-only), `80/tcp` (Apache HTTP), `443/tcp` (Apache HTTPS Proxy), `445/tcp` (Samba), `3000/tcp` (Gitea), `9090/tcp` (Cockpit), `9443/tcp` (Portainer).
  - Open ports on `public` zone (`enp0s3`): `80/tcp`, `443/tcp` ONLY.
- *[Insert Before & After Zenmap screenshots and explain every open port.]*

### 5.2 Hardened SSH & SELinux Status
- Drop-in `/etc/ssh/sshd_config.d/00-cyberguard.conf` verified with `sshd -t`.
- `getenforce` returns **`Enforcing`**. Booleans adjusted: `httpd_can_network_connect=1` (for HTTPS reverse proxy).

---

## 6. Operations (Apache, systemd Timer, PCP & `sos report`)

- **Apache Portal:** Custom dark cybersecurity intranet at `http://192.168.56.40` and `https://192.168.56.40` (self-signed TLS cert).
- **systemd Timer:** `cyberguard-backup.timer` triggers `cyberguard-backup.service` daily at 02:00 AM, archiving configs & portal to `/srv/archives/` (RAID 1). Verified in `systemctl list-timers` and `journalctl -u cyberguard-backup.service`.
- **PCP Metrics & Fault Diagnosis:** Induced CPU load spike (`yes > /dev/null &` for 10s, then `killall yes`) visualized in Cockpit Metrics & History, plus `sos report` generated from Cockpit Diagnostic Reports.

---

## 7. Podman Containers & Bonus Comparison (Cockpit Podman vs Portainer CE)

| Container | Image | Ports | Persistent Volume | Auto-Start Mechanism |
| :--- | :--- | :--- | :--- | :--- |
| `cyberguard-gitea` | `docker.io/gitea/gitea:latest` | `3000:3000`, `2222:22` | `/srv/containers/gitea:/data:Z` | Quadlet `/etc/containers/systemd/gitea.container` |
| `cyberguard-portainer` | `docker.io/portainer/portainer-ce:latest` | `9443:9443` | `/srv/containers/portainer:/data:Z` | Quadlet `/etc/containers/systemd/portainer.container` |

- **Cockpit Podman vs Portainer CE (+1 Bonus):** Cockpit Podman integrates natively with systemd/OS logs and requires zero extra containers, whereas Portainer CE provides richer multi-stack templates, visual volume/network inspection, and RBAC for teams.
- **Persistence Verified:** Created a test repository in Gitea, ran `sudo reboot`, and confirmed both `podman ps` and the Gitea repository survived the reboot.

---

## 8. Lessons Learned (Troubleshooting)

1. **SELinux Blocking Samba & Reverse Proxy:** Initially, Samba and Apache `ProxyPass` are blocked by SELinux in `Enforcing` mode. Instead of disabling SELinux, we applied `samba_share_t` (`semanage fcontext` + `restorecon`) and enabled `httpd_can_network_connect=1`.
2. **Podman `:Z` Volume Labeling:** Without `:Z` on `/srv/containers/gitea:/data:Z`, Gitea fails to write to `/data` due to SELinux `container_file_t` confinement.
3. **SSH Drop-in Precedence:** Naming the file `00-cyberguard.conf` ensures it is evaluated before `50-cloud-init.conf` or `50-redhat.conf`, guaranteeing `PasswordAuthentication no` takes effect.
