#!/usr/bin/env bash
# Relay: iPhone --(built-in L2TP/IPsec)--> this Linux box --(PPTP)--> upstream PPTP server
# Run as root on Ubuntu/Debian. UNTESTED: review before running.
# Usage: PPTP_SERVER=1.2.3.4 PPTP_USER=u PPTP_PASS=p \
#        VPN_PSK=sharedsecret VPN_USER=phone VPN_PASS=phonepass ./setup.sh
set -euo pipefail
: "${PPTP_SERVER:?}" "${PPTP_USER:?}" "${PPTP_PASS:?}" "${VPN_PSK:?}" "${VPN_USER:?}" "${VPN_PASS:?}"
SUBNET=192.168.42.0/24

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y libreswan xl2tpd ppp pptp-linux iptables

modprobe nf_conntrack_pptp nf_conntrack_proto_gre 2>/dev/null || true
cat >/etc/sysctl.d/99-relay.conf <<S
net.ipv4.ip_forward=1
net.ipv4.conf.all.accept_redirects=0
net.ipv4.conf.all.send_redirects=0
S
sysctl --system >/dev/null

# --- IPsec (what iOS connects to) ---
cat >/etc/ipsec.d/l2tp.conf <<S
conn l2tp-psk
  auto=add
  type=transport
  authby=secret
  left=%defaultroute
  leftprotoport=17/1701
  right=%any
  rightprotoport=17/%any
  pfs=no
  rekey=no
  ikev1-policy=accept
  ike=aes256-sha1;modp2048,aes128-sha1;modp2048,aes256-sha1;modp1024,aes128-sha1;modp1024,3des-sha1;modp1024
  phase2alg=aes256-sha1,aes128-sha1,3des-sha1
  dpddelay=30
  dpdtimeout=120
  dpdaction=clear
S
echo "%any %any : PSK \"$VPN_PSK\"" >/etc/ipsec.d/l2tp.secrets
chmod 600 /etc/ipsec.d/l2tp.secrets

# --- L2TP daemon ---
cat >/etc/xl2tpd/xl2tpd.conf <<S
[global]
port = 1701
[lns default]
ip range = 192.168.42.10-192.168.42.250
local ip = 192.168.42.1
require authentication = yes
name = l2tpd
pppoptfile = /etc/ppp/options.xl2tpd
length bit = yes
S
cat >/etc/ppp/options.xl2tpd <<S
ipcp-accept-local
ipcp-accept-remote
ms-dns 8.8.8.8
ms-dns 1.1.1.1
noccp
auth
mtu 1280
mru 1280
proxyarp
lcp-echo-interval 30
lcp-echo-failure 4
require-mschap-v2
S

# --- Upstream PPTP client ---
cat >/etc/ppp/peers/upstream <<S
pty "pptp $PPTP_SERVER --nolaunchpppd"
name $PPTP_USER
remotename PPTP
require-mschap-v2
require-mppe-128
noauth
nodefaultroute
persist
maxfail 0
ipparam upstream
S
cat >/etc/ppp/chap-secrets <<S
"$VPN_USER" l2tpd "$VPN_PASS" *
"$PPTP_USER" PPTP "$PPTP_PASS" *
S
chmod 600 /etc/ppp/chap-secrets

# Route only phone traffic through the PPTP link; the server itself stays on its normal route.
cat >/etc/ppp/ip-up.d/pptp-route <<S
#!/bin/sh
[ "\$PPP_IPPARAM" = upstream ] || exit 0
ip route replace default dev "\$PPP_IFACE" table 100
ip rule show | grep -q "from $SUBNET lookup 100" || ip rule add from $SUBNET table 100
iptables -t nat -C POSTROUTING -o "\$PPP_IFACE" -j MASQUERADE 2>/dev/null || iptables -t nat -A POSTROUTING -o "\$PPP_IFACE" -j MASQUERADE
iptables -t mangle -C FORWARD -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu 2>/dev/null || iptables -t mangle -A FORWARD -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu
S
cat >/etc/ppp/ip-down.d/pptp-route <<S
#!/bin/sh
[ "\$PPP_IPPARAM" = upstream ] || exit 0
ip route flush table 100 2>/dev/null
ip rule del from $SUBNET table 100 2>/dev/null
exit 0
S
chmod +x /etc/ppp/ip-up.d/pptp-route /etc/ppp/ip-down.d/pptp-route

systemctl enable --now ipsec xl2tpd
systemctl restart ipsec xl2tpd
pon upstream
echo "Done. Open UDP 500, 4500, 1701 on this server's firewall. Outbound TCP 1723 + GRE must be allowed."
echo "Check upstream link:  ip a show | grep -A2 ppp ; plog"
