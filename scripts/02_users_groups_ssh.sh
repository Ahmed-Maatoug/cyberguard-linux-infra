#!/usr/bin/env bash
# ==============================================================================
# Script: 02_users_groups_ssh.sh
# Package 2 (Session 2): Identities, Groups, Permissions & Key-Based SSH
# Topic 20: CyberGuard Corp.
#   Accounts: hassen (wheel, analysts), yasmine (analysts),
#             bassem (support), ext.auditor (expiring in 30 days)
# ==============================================================================

set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "[ERROR] Please run as root (sudo bash $0)" >&2
  exit 1
fi

echo "=== [Package 2] Creating Business Groups, Accounts, Policies & Directory Tree ==="

# 1. Create the two distinct business groups for Topic 20 + a shared group
#    Cockpit GUI: Accounts -> Groups -> Create New Group
groupadd -f analysts
groupadd -f support
groupadd -f cyberguard

# 2. Create the 4 required user accounts (idempotent: only create if missing)
#    -m: create home directory (/home/<user>)
#    -s /bin/bash: assign standard interactive Bash shell
#    -G: assign supplementary groups
id hassen      &>/dev/null || useradd -m -s /bin/bash -G wheel,analysts,cyberguard hassen
id yasmine     &>/dev/null || useradd -m -s /bin/bash -G analysts,cyberguard yasmine
id bassem      &>/dev/null || useradd -m -s /bin/bash -G support,cyberguard bassem
id ext.auditor &>/dev/null || useradd -m -s /bin/bash -G analysts ext.auditor

# 3. Set initial passwords for the accounts (CHANGE THESE before/during setup!)
#    chpasswd reads "username:password" pairs from stdin
echo "hassen:Cyber@2026!"      | chpasswd
echo "yasmine:Analyst@2026!"   | chpasswd
echo "bassem:Support@2026!"    | chpasswd
echo "ext.auditor:Audit@2026!" | chpasswd

# 4. Configure expiration date on the temporary account (ext.auditor: +30 days)
#    Cockpit GUI: Accounts -> ext.auditor -> Account Expiration
EXPIRY_DATE=$(date -d "+30 days" +%Y-%m-%d)
chage -E "${EXPIRY_DATE}" ext.auditor

# 5. Apply password policy (90-day max validity, 7-day warning before expiry)
#    Cockpit GUI: Accounts -> <user> -> Password -> Require password change every 90 days
for u in hassen yasmine bassem ext.auditor; do
  chage -M 90 -W 7 "${u}"
done

# 6. Create the isolated directory tree under /srv/cyberguard/
#    -p creates parent directories without error if they exist
mkdir -p /srv/cyberguard/analysts
mkdir -p /srv/cyberguard/support
mkdir -p /srv/cyberguard/shared

# 7. Assign ownership (chown user:group) and strict 770 permissions (chmod)
#    770 = rwxrwx--- (owner + group have full access; "others" have ZERO access!)
#    2770 adds the SGID bit (2) so any new file inside inherits the folder's group!
chown hassen:analysts   /srv/cyberguard/analysts
chmod 2770              /srv/cyberguard/analysts

chown hassen:support    /srv/cyberguard/support
chmod 2770              /srv/cyberguard/support

chown hassen:cyberguard /srv/cyberguard/shared
chmod 2770              /srv/cyberguard/shared

# Ensure parent /srv/cyberguard is traversable (755)
chmod 755 /srv/cyberguard

# 8. Prepare .ssh directories with strict permissions for key-based SSH
#    SSH refuses keys if ~/.ssh is not 700 or authorized_keys is not 600!
for u in hassen yasmine bassem ext.auditor; do
  USER_HOME=$(getent passwd "${u}" | cut -d: -f6)
  mkdir -p "${USER_HOME}/.ssh"
  touch "${USER_HOME}/.ssh/authorized_keys"
  chown -R "${u}:${u}" "${USER_HOME}/.ssh"
  chmod 700 "${USER_HOME}/.ssh"
  chmod 600 "${USER_HOME}/.ssh/authorized_keys"
done

echo "[ACTION REQUIRED] Paste your Windows public key (id_ed25519.pub) into:"
echo "  /home/hassen/.ssh/authorized_keys (or add it via Cockpit -> Accounts -> hassen -> Authorized Public SSH Keys)"
echo "=== [Package 2 Complete] ==="
