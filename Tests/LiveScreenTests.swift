import CoreImage
import UIKit
import XCTest
@testable import SkrinShare

/// Pelayan sebenar pada port sebenar: app patut mengesannya dan memaparkan QR yang betul.
final class LiveScreenTests: XCTestCase {
    @MainActor
    func testAppShowsScannableQRWhileBroadcasting() async throws {
        let address = try XCTUnwrap(LocalAddress.current(), "simulator tiada rangkaian")
        let server = ScreenServer(port: ServerInfo.port, page: Data(), pin: "123456")
        try server.start()
        defer { server.stop() }

        let window = try XCTUnwrap(UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.windows.first }.first)
        let detector = try XCTUnwrap(CIDetector(ofType: CIDetectorTypeQRCode, context: nil,
                                                options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]))
        var message: String?
        for _ in 0..<15 where message == nil {
            try await Task.sleep(nanoseconds: 1_000_000_000)
            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }
            try? image.pngData()?.write(to: URL(fileURLWithPath: "/tmp/skrinshare-live.png"))
            let features = detector.features(in: CIImage(cgImage: image.cgImage!))
            message = (features.first as? CIQRCodeFeature)?.messageString
        }
        XCTAssertEqual(message, "http://\(address):8080/#123456")
    }
}
