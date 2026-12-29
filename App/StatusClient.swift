import Foundation

/// Tanya extension (jika sedang bersiar) tentang PIN dan bilangan penonton.
enum StatusClient {
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 2
        config.connectionProxyDictionary = [:]
        return URLSession(configuration: config)
    }()

    static func fetch(port: UInt16 = ServerInfo.port) async -> ServerInfo? {
        let url = URL(string: "http://127.0.0.1:\(port)/local/info")!
        guard let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(ServerInfo.self, from: data)
    }
}
