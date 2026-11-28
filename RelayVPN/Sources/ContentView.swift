import SwiftUI
import NetworkExtension

struct ContentView: View {
    @StateObject private var vpn = VPNController()
    @AppStorage("server") private var server = ""
    @State private var psk = ""

    var connected: Bool { vpn.status == .connected || vpn.status == .connecting }

    var body: some View {
        NavigationStack {
            Form {
                Section("Server") {
                    TextField("Server IP / hostname", text: $server)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Pre-shared key", text: $psk)
                }
                Section {
                    Button(connected ? "Disconnect" : "Connect") {
                        if connected { vpn.disconnect() }
                        else { Task { await vpn.connect(server: server, psk: psk) } }
                    }.disabled(!connected && (server.isEmpty || psk.isEmpty))
                    Text("Status: \(label)")
                    if let e = vpn.error { Text(e).foregroundStyle(.red) }
                }
            }.navigationTitle("Relay VPN")
        }
    }

    var label: String {
        switch vpn.status {
        case .connected: "Connected"; case .connecting: "Connecting…"
        case .disconnecting: "Disconnecting…"; case .disconnected: "Disconnected"
        case .reasserting: "Reconnecting…"; default: "Not configured"
        }
    }
}
