# RelayVPN (iOS)
IKEv2 PSK client for the relay in ../pptp-relay (run add-ikev2.sh on the server).
Needs: Mac + Xcode, paid Apple Developer account (Personal VPN entitlement).
1. `brew install xcodegen && xcodegen` in this folder, open RelayVPN.xcodeproj.
2. Set your Team and a unique bundle ID in Signing & Capabilities; add the "Personal VPN" capability.
3. Run on your iPhone, enter server IP + PSK, tap Connect.
Untested code. IKEv2 with a shared key is only as strong as the key: use a long random one.
