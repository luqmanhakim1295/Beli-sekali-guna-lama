import CoreImage.CIFilterBuiltins
import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var info: ServerInfo?
    @State private var address: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Text("SkrinShare").font(.largeTitle.bold())
                if let info {
                    LiveView(info: info, address: address)
                } else {
                    idle
                }
                VStack(spacing: 8) {
                    BroadcastButton()
                        .frame(width: 88, height: 88)
                        .background(info == nil ? Color.blue : Color.red, in: Circle())
                        .overlay {
                            Image(systemName: info == nil ? "play.fill" : "stop.fill")
                                .font(.system(size: 34))
                                .foregroundStyle(.white)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    Text(info == nil ? "Tekan untuk mula" : "Tekan untuk berhenti")
                        .font(.headline)
                }
            }
            .padding(24)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            var misses = 0
            while !Task.isCancelled {
                address = LocalAddress.current()
                if let latest = await StatusClient.fetch() {
                    info = latest
                    misses = 0
                } else {
                    // Satu bacaan lambat tidak patut membuatkan QR hilang.
                    misses += 1
                    if misses >= 2 { info = nil }
                }
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
        }
    }

    private var idle: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Sambung kedua-dua phone ke WiFi yang sama", systemImage: "1.circle.fill")
            Label("Tekan butang di bawah, kemudian Start Broadcast", systemImage: "2.circle.fill")
            Label("Scan QR yang keluar dengan phone kedua", systemImage: "3.circle.fill")
            if address == nil {
                Label("iPhone belum disambung ke WiFi", systemImage: "wifi.slash")
                    .foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct LiveView: View {
    let info: ServerInfo
    let address: String?

    var body: some View {
        VStack(spacing: 16) {
            if let address {
                let base = "http://\(address):\(ServerInfo.port)"
                // PIN di belakang # tidak dihantar dalam URL permintaan.
                if let code = Self.qr("\(base)/#\(info.pin)") {
                    Image(uiImage: code)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 220, height: 220)
                        .padding(12)
                        .background(.white, in: RoundedRectangle(cornerRadius: 16))
                        .accessibilityLabel("Kod QR untuk phone kedua")
                }
                Text("Scan dengan kamera phone kedua, atau buka:")
                    .font(.subheadline).foregroundStyle(.secondary)
                Text(base).font(.title3.monospaced()).textSelection(.enabled)
            } else {
                Label("iPhone belum disambung ke WiFi", systemImage: "wifi.slash")
                    .foregroundStyle(.red)
            }
            Text("PIN \(info.pin)").font(.title.monospaced().bold())
            Label("\(info.viewers) penonton", systemImage: "eye")
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }

    private static func qr(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let output = filter.outputImage,
              let image = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: image)
    }
}
