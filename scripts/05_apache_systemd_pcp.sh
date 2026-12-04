#!/usr/bin/env bash
# ==============================================================================
# Script: 05_apache_systemd_pcp.sh
# Package 5 (Session 5): Apache Portal (+HTTPS Reverse Proxy Bonus),
#                        Automatic Security Updates, systemd Timer, PCP Metrics
# Topic 20: CyberGuard Corp. (srv-cyber · 192.168.56.40)
# ==============================================================================

set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Please run as root (sudo bash $0)" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=== [Package 5] Installing Apache, TLS Cert, Auto-Updates, systemd Timer & PCP ==="

# 1. Install Apache (httpd), mod_ssl (HTTPS), openssl, and dnf-automatic
dnf -y install httpd mod_ssl openssl dnf-automatic

# 2. Deploy the custom CyberGuard HTML/CSS portal to /var/www/html/cyberguard
mkdir -p /var/www/html/cyberguard
cp "${SCRIPT_DIR}/../website/index.html" /var/www/html/cyberguard/
cp "${SCRIPT_DIR}/../website/styles.css" /var/www/html/cyberguard/

# Fix ownership & SELinux context (httpd_sys_content_t) so Apache can serve the files
chown -R apache:apache /var/www/html/cyberguard
chmod -R 755 /var/www/html/cyberguard
restorecon -Rv /var/www/html/cyberguard

# 3. Generate a self-signed TLS certificate for HTTPS (+1 Bonus Point)
#    Valid for 365 days, Subject Alternative Name (SAN) for IP 192.168.56.40
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout /etc/pki/tls/private/cyberguard.key \
  -out /etc/pki/tls/certs/cyberguard.crt \
  -subj "/C=TN/ST=Sousse/L=Sousse/O=CyberGuard Corp/CN=srv-cyber.cyberguard.local" \
  -addext "subjectAltName=DNS:srv-cyber.cyberguard.local,IP:192.168.56.40"
chmod 600 /etc/pki/tls/private/cyberguard.key

# 4. Allow Apache (httpd) to make outbound local connections to proxy Gitea (:3000)
#    Under SELinux Enforcing, httpd_can_network_connect defaults to OFF!
setsebool -P httpd_can_network_connect 1

# 5. Deploy Apache VirtualHost configuration & test syntax before starting
cp "${SCRIPT_DIR}/../configs/cyberguard-portal.conf" /etc/httpd/conf.d/cyberguard-portal.conf
httpd -t
systemctl enable --now httpd

# 6. Enable automatic security updates (dnf-automatic)
#    Cockpit GUI: Software Updates -> Automatic Updates -> Security Updates Only
sed -i 's/^upgrade_type = .*/upgrade_type = security/' /etc/dnf/automatic.conf
sed -i 's/^apply_updates = .*/apply_updates = yes/' /etc/dnf/automatic.conf
systemctl enable --now dnf-automatic.timer

# 7. Deploy and enable the custom systemd backup service + timer
cp "${SCRIPT_DIR}/../configs/cyberguard-backup.service" /etc/systemd/system/
cp "${SCRIPT_DIR}/../configs/cyberguard-backup.timer"   /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now cyberguard-backup.timer

# Run the backup service once immediately to verify it writes to /srv/archives/
systemctl start cyberguard-backup.service
ls -lh /srv/archives/

# 8. Enable Performance Co-Pilot (PCP) for Cockpit Metrics & History
systemctl enable --now pmcd pmlogger

echo "=== [Package 5 Complete] ==="
echo "Verify timers with: systemctl list-timers --all | grep cyberguard"
