import Foundation

/// A connection-scoped request. Only take ownership of automatic, unsubscribed
/// daytime HR. Every exit after enable must give it back in that same state.
struct LivePulse {
    enum Stage { case status, enable, subscribe, collecting, unsubscribe, restore, confirm, done }
    private(set) var stage: Stage = .status
    private(set) var changed = false
    private(set) var restored = false
    private(set) var frames = 0
    private(set) var samples = [Int]()
    private(set) var accepted = 0
    private(set) var lastBeat: Date?
    private(set) var lastFrame: Date?
    private(set) var lastState: UInt8?
    private(set) var lastStatus: UInt8?
    private(set) var refusal: UInt8?
    private(set) var renewals = 0
    let sustained: Bool

    init(sustained: Bool = false) { self.sustained = sustained }

    static let release = Data([47,3,38,2,0])
    static let automatic = Data([47,3,34,2,1])

    var command: Data? {
        switch stage {
        case .status, .confirm: return RingFeature.daytime.statusRequest
        case .enable: return Data([47,3,34,2,3])
        case .subscribe: return Data([47,3,38,2,2])
        case .unsubscribe: return Self.release
        case .restore: return Self.automatic
        case .collecting, .done: return nil
        }
    }

    func shouldRestart(started: Date, now: Date) -> Bool {
        // A first measurement can take considerably longer than 15 seconds.
        // Only recycle a silent stream. Keep a working one connected.
        now.timeIntervalSince(started) >= 26 && now.timeIntervalSince(lastFrame ?? started) > 13
    }

    mutating func renew() {
        guard sustained, stage == .collecting else { return }
        renewals += 1
        stage = .enable
    }

    mutating func expire() {
        switch stage {
        case .status, .confirm: stage = .done
        case .unsubscribe: stage = .restore
        case .restore: stage = .confirm
        case .done: break
        default: stage = .unsubscribe
        }
    }

    mutating func receive(_ packet: Data, at now: Date = Date()) {
        let b = Array(packet)
        guard b.count >= 5, b[0] == 47, b.count == Int(b[1])+2, b[3] == 2 else { return }
        switch (stage, b[2]) {
        case (.status, 33), (.confirm, 33):
            guard b.count == 8 else { return }
            lastStatus = b[5]
            lastState = b[6]
            let normal = b[4] == 1 && b[7] == 0
            if stage == .confirm {
                restored = normal
                stage = .done
            } else if normal {
                changed = true
                stage = .enable
            } else { stage = .done }
        case (.enable, 35):
            guard b.count == 5 else { return }
            if b[4] == 0 { stage = .subscribe }
            else if renewals > 0 { refusal = b[4]; stage = .unsubscribe }
            else { refusal = b[4]; changed = false; stage = .done }
        case (.subscribe, 39):
            guard b.count == 5 else { return }
            if b[4] == 0 { stage = .collecting }
            else { refusal = b[4]; stage = .unsubscribe }
        case (.collecting, 40),
             (.enable, 40) where renewals > 0,
             (.subscribe, 40) where renewals > 0:
            guard b.count >= 10 else { return }
            frames += 1
            lastFrame = now
            lastStatus = b[4]
            lastState = b[5]
            let packed = Int(b[8]) | Int(b[9]) << 8
            let ms = packed & 4095
            guard packed >> 12 == 1, HeartRate.fromInterval(ms) != nil else { return }
            accepted += 1
            if samples.count >= 256 { samples.removeFirst() }
            samples.append(ms)
            lastBeat = now
            if !sustained && accepted >= 6 { stage = .unsubscribe }
        case (.unsubscribe, 39): stage = .restore
        case (.restore, 35): stage = .confirm
        default: break
        }
    }
}

/// This preview expires between bursts. Historical charts use the ring's
/// timestamped records, so streaming and syncing never double-count a beat.
struct PulsePreview: Equatable {
    private(set) var observed: Date?
    private var intervals: [Int] = []
    var bpm: Int? {
        let values = intervals.sorted()
        guard !values.isEmpty else { return nil }
        return HeartRate.fromInterval((values[(values.count-1)/2] + values[values.count/2])/2)
    }
    mutating func add(_ ms: Int, at date: Date) {
        guard HeartRate.fromInterval(ms) != nil else { return }
        expire(at: date)
        observed = date
        intervals = Array((intervals + [ms]).suffix(5))
    }
    mutating func expire(at date: Date) {
        if let observed, date.timeIntervalSince(observed) >= 6 || date < observed {
            self = PulsePreview()
        }
    }
}
