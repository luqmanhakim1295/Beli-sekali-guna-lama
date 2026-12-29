import CoreVideo
import UIKit
import XCTest
@testable import SkrinShare

final class ServerTests: XCTestCase {
    private static var nextPort: UInt16 = 18080
    private var server: ScreenServer!
    private var port: UInt16 = 0

    override func setUp() async throws {
        Self.nextPort += 1
        port = Self.nextPort
        server = ScreenServer(port: port, page: Data("<h1>halaman</h1>".utf8), pin: "123456")
        let ready = expectation(description: "sedia")
        server.onReady = { error in
            XCTAssertNil(error)
            ready.fulfill()
        }
        try server.start()
        await fulfillment(of: [ready], timeout: 5)
    }

    override func tearDown() { server.stop() }

    private func get(_ path: String, pin: String? = nil, host: String = "127.0.0.1") async throws
        -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: URL(string: "http://\(host):\(port)\(path)")!)
        request.setValue(pin, forHTTPHeaderField: "X-PIN")
        let (data, response) = try await URLSession.shared.data(for: request)
        return (data, response as! HTTPURLResponse)
    }

    func testPageAndUnknownPath() async throws {
        let (data, response) = try await get("/")
        XCTAssertEqual(response.statusCode, 200)
        XCTAssertEqual(String(decoding: data, as: UTF8.self), "<h1>halaman</h1>")
        let (_, missing) = try await get("/tiada")
        XCTAssertEqual(missing.statusCode, 404)
    }

    func testAppReadsPINOverLoopback() async throws {
        let started = Date()
        do {
            let info = try await StatusClient.load(port: port)
            print("BACAAN-PIN ok \(Date().timeIntervalSince(started))s")
            XCTAssertEqual(info.pin, "123456")
            XCTAssertEqual(info.viewers, 0)
        } catch {
            XCTFail("BACAAN-PIN gagal selepas \(Date().timeIntervalSince(started))s: \(error)")
        }
    }

    func testPINIsNotGivenToOtherHosts() async throws {
        let (_, rebinding) = try await get("/local/info", host: "localhost")
        XCTAssertEqual(rebinding.statusCode, 404)
        if let lan = LocalAddress.current() {
            let (_, response) = try await get("/local/info", host: lan)
            XCTAssertEqual(response.statusCode, 404)
        }
    }

    func testFrameNeedsPINAndBlocksGuessing() async throws {
        server.frames.publish { _ in Data("jpeg".utf8) }
        let (_, none) = try await get("/frame")
        XCTAssertEqual(none.statusCode, 401)
        for _ in 0..<5 {
            let (_, wrong) = try await get("/frame", pin: "000000")
            XCTAssertEqual(wrong.statusCode, 401)
        }
        let (_, blocked) = try await get("/frame", pin: "123456")
        XCTAssertEqual(blocked.statusCode, 429)
    }

    func testFramesAdvanceAndSkipToLatest() async throws {
        server.frames.publish { _ in Data("satu".utf8) }
        let (one, first) = try await get("/frame?after=0", pin: "123456")
        XCTAssertEqual(String(decoding: one, as: UTF8.self), "satu")
        XCTAssertEqual(first.value(forHTTPHeaderField: "X-Seq"), "1")

        server.frames.publish { _ in XCTFail("frame lama tidak patut di-encode"); return nil }
        server.frames.publish { _ in Data("tiga".utf8) }
        let (three, third) = try await get("/frame?after=1", pin: "123456")
        XCTAssertEqual(String(decoding: three, as: UTF8.self), "tiga")
        XCTAssertEqual(third.value(forHTTPHeaderField: "X-Seq"), "3")

        // Permintaan menunggu sehingga frame baru tiba.
        async let waiting = get("/frame?after=3", pin: "123456")
        try await Task.sleep(nanoseconds: 300_000_000)
        server.frames.publish { _ in Data("empat".utf8) }
        let (four, _) = try await waiting
        XCTAssertEqual(String(decoding: four, as: UTF8.self), "empat")

        let info = await StatusClient.fetch(port: port)
        XCTAssertEqual(info?.viewers, 1)
    }

    func testEncoderScalesAndRotates() throws {
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, 1180, 2556, kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
                            [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &buffer)
        let pixels = try XCTUnwrap(buffer)
        let encoder = FrameEncoder()

        let tall = try XCTUnwrap(encoder.jpeg(from: pixels, orientation: .up, quality: .sharp))
        let tallSize = try XCTUnwrap(UIImage(data: tall)).size
        XCTAssertEqual(tallSize.height, 1600, accuracy: 1)
        XCTAssertLessThan(tallSize.width, tallSize.height)

        let wide = try XCTUnwrap(encoder.jpeg(from: pixels, orientation: .right, quality: .smooth))
        let wideSize = try XCTUnwrap(UIImage(data: wide)).size
        XCTAssertEqual(wideSize.width, 960, accuracy: 1)
        XCTAssertLessThan(wideSize.height, wideSize.width)
    }
}
