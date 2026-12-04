# CyberGuard Corp. — Hardened Rocky Linux 10 Server (`srv-cyber`)

> **Capstone System Administration Project (Topic 20)** · École Polytechnique de Sousse

A production-ready, automated, and fully documented Linux server infrastructure built on **Rocky Linux 10** with **SELinux Enforcing**, **LVM + RAID 1** storage, **Key-Only SSH**, **Least-Privilege `firewalld`**, **Apache HTTPS Reverse Proxy**, and **Podman Quadlets** (**Gitea** + **Portainer CE**).

## Key Features
- **System & Console:** Cockpit (`:9090`) with `storaged`, `podman`, `sosreport`, and `pcp` metrics.
- **Identity & RBAC:** Isolated department groups (`analysts`, `support`), `2770` SGID folders, password aging, and expiring guest accounts.
- **Storage & Fault Tolerance:** Online-extensible LVM XFS (`/srv/share/Audits` via Samba) + RAID 1 mirror (`/dev/md0` on `/srv/archives`).
- **Hardening:** `00-cyberguard.conf` SSH drop-in (`PermitRootLogin no`, `PasswordAuthentication no`), `internal` vs `public` firewalld zones, SELinux `Enforcing`.
- **Automation & Containers:** Daily `systemd` backup timer + persistent **Gitea** (`:3000`) and **Portainer CE** (`:9443`) managed via Podman Quadlets.

## Repository Structure
- `scripts/` — Idempotent, line-by-line commented Bash deployment scripts (`01`–`07`).
- `configs/` — Hardened SSH, Samba, Apache TLS, `systemd` timer, and Podman Quadlet configs.
- `website/` — Custom dark cybersecurity-themed Apache intranet portal.
- `docs/` — Print-ready Operations Report & Exam Defense Study Guide.
