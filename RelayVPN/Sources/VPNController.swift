import Foundation
import NetworkExtension
import Security

/// IKEv2 (pre-shared key) client for the relay server. Untested: build in Xcode.
@MainActor
final class VPNController: ObservableObject {
    @Published var status: NEVPNStatus = .invalid
    @Published var error: String?
    private let manager = NEVPNManager.shared()
    private var observer: NSObjectProtocol?

    init() {
        observer = NotificationCenter.default.addObserver(
            forName: .NEVPNStatusDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.status = self?.manager.connection.status ?? .invalid }
        }
        manager.loadFromPreferences { [weak self] _ in
            Task { @MainActor in self?.status = self?.manager.connection.status ?? .invalid }
        }
    }

    func connect(server: String, psk: String) async {
        error = nil
        do {
            try await manager.loadFromPreferences()
            let p = NEVPNProtocolIKEv2()
            p.serverAddress = server
            p.remoteIdentifier = server
            p.localIdentifier = "iphone"
            p.authenticationMethod = .sharedSecret
            p.sharedSecretReference = try keychainRef(psk)
            p.useExtendedAuthentication = false
            p.disconnectOnSleep = false
            manager.protocolConfiguration = p
            manager.localizedDescription = "Relay VPN"
            manager.isEnabled = true
            manager.isOnDemandEnabled = false
            try await manager.saveToPreferences()
            try await manager.loadFromPreferences()
            try manager.connection.startVPNTunnel()
        } catch { self.error = error.localizedDescription }
    }

    func disconnect() { manager.connection.stopVPNTunnel() }

    private func keychainRef(_ secret: String) throws -> Data {
        let tag = "relayvpn.psk"
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                   kSecAttrService as String: tag]
        SecItemDelete(base as CFDictionary)
        var add = base
        add[kSecValueData as String] = Data(secret.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAlways
        add[kSecReturnPersistentRef as String] = true
        var out: CFTypeRef?
        let st = SecItemAdd(add as CFDictionary, &out)
        guard st == errSecSuccess, let ref = out as? Data else {
            throw NSError(domain: "Keychain", code: Int(st))
        }
        return ref
    }
}
