#!/usr/bin/env bash
# Adds an IKEv2 PSK endpoint (for the RelayVPN app) to the relay server. UNTESTED.
# Usage: VPN_PSK=secret ./add-ikev2.sh   (run after setup.sh)
set -euo pipefail
: "${VPN_PSK:?}"
apt-get install -y strongswan strongswan-pki libcharon-extra-plugins
# libreswan (L2TP) and strongSwan both want ports 500/4500: stop libreswan if you only use the app.
cat >/etc/ipsec.conf <<S
conn ikev2
  auto=add
  keyexchange=ikev2
  left=%any
  leftauth=psk
  right=%any
  rightauth=psk
  rightsourceip=192.168.43.0/24
  rightdns=8.8.8.8,1.1.1.1
  leftsubnet=0.0.0.0/0
  ike=aes256-sha256-modp2048,aes128-sha1-modp1024!
  esp=aes256-sha256,aes128-sha1!
S
echo ": PSK \"$VPN_PSK\"" >/etc/ipsec.secrets
chmod 600 /etc/ipsec.secrets
ip rule show | grep -q "from 192.168.43.0/24 lookup 100" || ip rule add from 192.168.43.0/24 table 100
systemctl disable --now ipsec xl2tpd 2>/dev/null || true
systemctl enable --now strongswan-starter
echo "IKEv2 ready. UDP 500/4500 must be open."
