# PPTP relay for iPhone (no app needed)

iPhone --L2TP/IPsec (built in)--> your Linux server --PPTP--> target PPTP server

1. Get a Linux server (Ubuntu 22.04) whose host allows outbound GRE (IP proto 47) and TCP 1723.
   Open inbound UDP 500, 4500, 1701.
2. `sudo PPTP_SERVER=... PPTP_USER=... PPTP_PASS=... VPN_PSK=... VPN_USER=... VPN_PASS=... ./setup.sh`
3. On the iPhone: Settings > General > VPN & Device Management > VPN > Add VPN Configuration
   - Type: L2TP, Server: <your server IP>, Account: VPN_USER, Password: VPN_PASS, Secret: VPN_PSK
   - Send All Traffic: on
4. Toggle it on.

Notes: untested script. L2TP/IPsec with a PSK is weak and PPTP is broken; treat traffic as unprotected.
Choose long random VPN_PSK/VPN_PASS. If it fails: `journalctl -u ipsec -u xl2tpd`.
