import Foundation

/// Maklumat yang extension beri kepada app melalui 127.0.0.1.
/// Cara ini mengelak App Group, yang boleh rosak bila IPA ditandatangan semula.
struct ServerInfo: Codable, Equatable {
    static let port: UInt16 = 8080

    var pin: String
    var viewers: Int
}
