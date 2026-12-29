import Foundation
import Network

/// Pelayan HTTP kecil (GET sahaja) yang berjalan dalam broadcast extension.
///
///   GET /             halaman penonton
///   GET /frame        JPEG terkini; perlukan header X-PIN
///   GET /local/info   PIN dan bilangan penonton; hanya dari iPhone ini
final class ScreenServer {
    private static let maxConnections = 16
    private static let maxHeaderBytes = 8 * 1024
    private static let maxPINFailures = 5
    private static let blockSeconds: TimeInterval = 60
    private static let idleSeconds: TimeInterval = 30

    private struct Failures {
        var count = 0
        var blockedUntil = Date.distantPast
    }

    private final class Client {
        let connection: NWConnection
        let address: Data
        let isLoopback: Bool
        var buffer = Data()
        var lastActivity = Date()

        init(connection: NWConnection, address: IPv4Address) {
            self.connection = connection
            self.address = address.rawValue
            self.isLoopback = address.rawValue.first == 127
        }
    }

    let pin: String
    let frames = FrameStore()
    /// Dipanggil sekali: nil bila sedia, atau ralat jika gagal.
    var onReady: ((Error?) -> Void)?

    private let port: UInt16
    private let page: Data
    private let queue = DispatchQueue(label: "skrin.server")
    private var listener: NWListener?
    private var sweepTimer: DispatchSourceTimer?
    private var clients: [ObjectIdentifier: Client] = [:]
    private var failures: [Data: Failures] = [:]
    private var viewers: [Data: Date] = [:]

    init(port: UInt16, page: Data, pin: String = ScreenServer.randomPIN()) {
        self.port = port
        self.page = page
        self.pin = pin
    }

    static func randomPIN() -> String {
        String(format: "%06d", Int.random(in: 0..<1_000_000))
    }

    func start() throws {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        let parameters = NWParameters(tls: nil, tcp: tcp)
        parameters.allowLocalEndpointReuse = true
        parameters.prohibitedInterfaceTypes = [.cellular]
        (parameters.defaultProtocolStack.internetProtocol as? NWProtocolIP.Options)?.version = .v4

        let listener = try NWListener(using: parameters, on: NWEndpoint.Port(rawValue: port)!)
        listener.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready: self?.reportReady(nil)
            case .failed(let error), .waiting(let error): self?.reportReady(error)
            default: break
            }
        }
        listener.newConnectionHandler = { [weak self] in self?.accept($0) }
        listener.start(queue: queue)
        self.listener = listener

        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 10, repeating: 10)
        timer.setEventHandler { [weak self] in self?.sweep() }
        timer.resume()
        sweepTimer = timer
    }

    func stop() {
        queue.sync {
            sweepTimer?.cancel()
            listener?.cancel()
            clients.values.forEach { $0.connection.cancel() }
            clients.removeAll()
        }
    }

    private func reportReady(_ error: Error?) {
        let callback = onReady
        onReady = nil
        callback?(error)
    }

    // MARK: - Sambungan

    private func accept(_ connection: NWConnection) {
        guard clients.count < Self.maxConnections,
              case .hostPort(host: .ipv4(let address), port: _) = connection.endpoint else {
            connection.cancel()
            return
        }
        let client = Client(connection: connection, address: address)
        clients[ObjectIdentifier(client)] = client
        connection.stateUpdateHandler = { [weak self, weak client] state in
            guard let self, let client else { return }
            switch state {
            case .failed, .cancelled: self.clients.removeValue(forKey: ObjectIdentifier(client))
            default: break
            }
        }
        connection.start(queue: queue)
        receive(client)
    }

    private func sweep() {
        let now = Date()
        for client in clients.values
        where now.timeIntervalSince(client.lastActivity) > Self.idleSeconds {
            client.connection.cancel()
        }
        failures = failures.filter { $0.value.count > 0 || $0.value.blockedUntil > now }
    }

    private func receive(_ client: Client) {
        client.connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) {
            [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data { client.buffer.append(data) }
            if error != nil || (isComplete && data == nil) {
                client.connection.cancel()
                return
            }
            self.process(client)
        }
    }

    private func process(_ client: Client) {
        guard let end = client.buffer.range(of: Data("\r\n\r\n".utf8)) else {
            if client.buffer.count > Self.maxHeaderBytes {
                client.connection.cancel()
            } else {
                receive(client)
            }
            return
        }
        let head = String(decoding: client.buffer[..<end.lowerBound], as: UTF8.self)
        client.buffer = Data(client.buffer[end.upperBound...])
        client.lastActivity = Date()
        guard let request = Request(head) else {
            client.connection.cancel()
            return
        }
        route(request, client)
    }

    // MARK: - Laluan

    private struct Request {
        let path: String
        let query: [String: String]
        let headers: [String: String]

        init?(_ head: String) {
            let lines = head.components(separatedBy: "\r\n")
            let parts = lines[0].split(separator: " ")
            guard parts.count == 3, parts[0] == "GET",
                  let url = URLComponents(string: String(parts[1])) else { return nil }
            path = url.path
            var query: [String: String] = [:]
            for item in url.queryItems ?? [] { query[item.name] = item.value }
            self.query = query
            var headers: [String: String] = [:]
            for line in lines.dropFirst() {
                guard let colon = line.firstIndex(of: ":") else { continue }
                headers[line[..<colon].lowercased()] =
                    line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            }
            self.headers = headers
        }
    }

    private func route(_ request: Request, _ client: Client) {
        switch request.path {
        case "/":
            respond(client, "200 OK", type: "text/html; charset=utf-8", body: page, extra: [
                "Content-Security-Policy":
                    "default-src 'none'; img-src data:; style-src 'unsafe-inline'; script-src 'unsafe-inline'; "
                    + "connect-src 'self'; frame-ancestors 'none'",
            ])
        case "/frame":
            frame(request, client)
        case "/local/info":
            // Semakan Host menghalang laman web lain daripada membaca PIN melalui DNS rebinding.
            guard client.isLoopback, request.headers["host"] == "127.0.0.1:\(port)" else {
                respond(client, "404 Not Found")
                return
            }
            let cutoff = Date().addingTimeInterval(-15)
            viewers = viewers.filter { $0.value > cutoff }
            let info = ServerInfo(pin: pin, viewers: viewers.count)
            respond(client, "200 OK", type: "application/json",
                    body: (try? JSONEncoder().encode(info)) ?? Data())
        default:
            respond(client, "404 Not Found")
        }
    }

    private func frame(_ request: Request, _ client: Client) {
        var record = failures[client.address] ?? Failures()
        if record.blockedUntil > Date() {
            respond(client, "429 Too Many Requests")
            return
        }
        guard let given = request.headers["x-pin"], given == pin else {
            if request.headers["x-pin"] != nil {
                record.count += 1
                if record.count >= Self.maxPINFailures {
                    record = Failures(blockedUntil: Date().addingTimeInterval(Self.blockSeconds))
                }
                failures[client.address] = record
            }
            respond(client, "401 Unauthorized")
            return
        }
        failures[client.address] = nil
        viewers[client.address] = Date()

        let after = request.query["after"].flatMap { Int($0) } ?? 0
        let quality = request.query["q"].flatMap { Int($0) }.flatMap(FrameQuality.init) ?? .sharp
        frames.next(after: after, quality: quality, timeout: 10) { [weak self] frame in
            self?.queue.async {
                guard let self else { return }
                if let frame {
                    self.respond(client, "200 OK", type: "image/jpeg", body: frame.jpeg,
                                 extra: ["X-Seq": String(frame.seq)])
                } else {
                    self.respond(client, "204 No Content")
                }
            }
        }
    }

    private func respond(_ client: Client, _ status: String, type: String? = nil,
                         body: Data = Data(), extra: [String: String] = [:]) {
        var head = "HTTP/1.1 \(status)\r\nCache-Control: no-store\r\n"
            + "X-Content-Type-Options: nosniff\r\n"
        if !status.hasPrefix("204") { head += "Content-Length: \(body.count)\r\n" }
        if let type { head += "Content-Type: \(type)\r\n" }
        for (name, value) in extra { head += "\(name): \(value)\r\n" }
        head += "\r\n"
        client.connection.send(content: Data(head.utf8) + body,
                               completion: .contentProcessed { [weak self] error in
            guard let self else { return }
            if error != nil {
                client.connection.cancel()
                return
            }
            client.lastActivity = Date()
            self.process(client)
        })
    }
}
