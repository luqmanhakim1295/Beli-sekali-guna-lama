import CoreMedia
import ImageIO
import ReplayKit

final class SampleHandler: RPBroadcastSampleHandler {
    private var server: ScreenServer?
    private let encoder = FrameEncoder()

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        guard let url = Bundle.main.url(forResource: "viewer", withExtension: "html"),
              let page = try? Data(contentsOf: url) else {
            fail("Fail viewer.html tiada dalam app.")
            return
        }
        let server = ScreenServer(port: ServerInfo.port, page: page)
        server.onReady = { [weak self] error in
            if let error { self?.fail("Pelayan tidak dapat dimulakan: \(error.localizedDescription)") }
        }
        do {
            try server.start()
            self.server = server
        } catch {
            fail("Pelayan tidak dapat dimulakan: \(error.localizedDescription)")
        }
    }

    override func broadcastFinished() {
        server?.stop()
        server = nil
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer,
                                      with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .video, let server,
              CMSampleBufferDataIsReady(sampleBuffer),
              let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let raw = CMGetAttachment(sampleBuffer, key: RPVideoSampleOrientationKey as CFString,
                                  attachmentModeOut: nil) as? NSNumber
        let orientation = raw.flatMap { CGImagePropertyOrientation(rawValue: $0.uint32Value) } ?? .up
        let encoder = self.encoder
        server.frames.publish { quality in
            encoder.jpeg(from: pixels, orientation: orientation, quality: quality)
        }
    }

    private func fail(_ message: String) {
        finishBroadcastWithError(NSError(domain: "SkrinShare", code: 1,
                                         userInfo: [NSLocalizedDescriptionKey: message]))
    }
}
