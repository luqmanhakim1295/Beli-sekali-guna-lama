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

    @MainActor
    func testWholeCircleOpensBroadcastPicker() async throws {
        try await Task.sleep(nanoseconds: 1_000_000_000)
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.windows.first }.first)
        let picker = try XCTUnwrap(find(PickerView.self, in: window))
        XCTAssertTrue(picker.preferredExtension?.hasSuffix(".broadcast") == true)
        XCTAssertEqual(picker.bounds.width, 88, accuracy: 1)
        for point in [CGPoint(x: 44, y: 44), CGPoint(x: 8, y: 44), CGPoint(x: 80, y: 44),
                      CGPoint(x: 44, y: 8), CGPoint(x: 44, y: 80)] {
            let hit = window.hitTest(picker.convert(point, to: window), with: nil)
            let button = try XCTUnwrap(hit as? UIButton, "\(point) kena \(String(describing: hit))")
            XCTAssertTrue(button.isDescendant(of: picker))
            XCTAssertFalse(button.allTargets.isEmpty)
        }
    }

    @MainActor
    private func find<T: UIView>(_ type: T.Type, in view: UIView) -> T? {
        if let match = view as? T { return match }
        for child in view.subviews {
            if let match = find(type, in: child) { return match }
        }
        return nil
    }
}
