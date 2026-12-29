import Foundation

enum FrameQuality: Int {
    case smooth = 1
    case sharp = 2
}

struct Frame {
    let seq: Int
    let jpeg: Data
}

/// Simpan frame terkini sahaja. JPEG hanya dibuat bila ada penonton menunggu,
/// jadi penonton yang lambat melangkau frame dan tidak menambah lag atau memori.
final class FrameStore {
    typealias Encode = (FrameQuality) -> Data?

    private struct Waiter {
        let after: Int
        let quality: FrameQuality
        let reply: (Frame?) -> Void
    }

    private let queue = DispatchQueue(label: "skrin.frames")
    private let encodeQueue = DispatchQueue(label: "skrin.encode", qos: .userInitiated)
    private var seq = 0
    private var pending: Encode?          // frame terkini yang belum di-encode
    private var cached: Frame?
    private var encoding = false
    private var waiters: [Int: Waiter] = [:]
    private var nextWaiterID = 0

    func publish(_ encode: @escaping Encode) {
        queue.async {
            self.seq += 1
            self.pending = encode
            self.pump()
        }
    }

    /// Balas dengan frame yang lebih baru daripada `after`, atau nil bila tamat masa.
    func next(after: Int, quality: FrameQuality, timeout: TimeInterval,
              reply: @escaping (Frame?) -> Void) {
        queue.async {
            // Nombor dari siaran lama boleh lebih besar daripada nombor semasa.
            let after = after > self.seq ? 0 : after
            if self.pending == nil, let cached = self.cached, cached.seq > after {
                reply(cached)
                return
            }
            let id = self.nextWaiterID
            self.nextWaiterID += 1
            self.waiters[id] = Waiter(after: after, quality: quality, reply: reply)
            self.queue.asyncAfter(deadline: .now() + timeout) { [weak self] in
                self?.waiters.removeValue(forKey: id)?.reply(nil)
            }
            self.pump()
        }
    }

    private func pump() {
        guard !encoding, let encode = pending, let waiter = waiters.values.first else { return }
        let frameSeq = seq
        pending = nil
        encoding = true
        encodeQueue.async {
            let jpeg = autoreleasepool { encode(waiter.quality) }
            self.queue.async {
                self.encoding = false
                if let jpeg {
                    let frame = Frame(seq: frameSeq, jpeg: jpeg)
                    self.cached = frame
                    for (id, waiter) in self.waiters where waiter.after < frameSeq {
                        self.waiters.removeValue(forKey: id)
                        waiter.reply(frame)
                    }
                }
                self.pump()
            }
        }
    }
}
