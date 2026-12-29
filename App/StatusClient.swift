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
        try? await load(port: port)
    }

    static func load(port: UInt16) async throws -> ServerInfo {
        let url = URL(string: "http://127.0.0.1:\(port)/local/info")!
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(ServerInfo.self, from: data)
    }
}
