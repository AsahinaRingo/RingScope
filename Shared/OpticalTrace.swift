import Foundation

/// Ring 4 optical readings have sample order, but no verified per-sample clock.
/// Only decode a contiguous run from a full signed 24-bit reference value.
struct OpticalTrace: Equatable {
    static let separation: UInt32 = 20   // two seconds in ring ticks
    let start: UInt32
    private(set) var samples = [Int]()
    private(set) var partial = false
    private var prior: UInt32?

    init(start: UInt32) { self.start = start }

    // Each call receives one original record. The running value is carried
    // across adjacent packets, never across a capture boundary.
    mutating func append(_ record: SensorRecord) -> Bool {
        guard record.type == 0x81, record.ringTicks >= start else { return false }
        if let prior {
            guard record.ringTicks > prior else { partial = true; return false }
            guard record.ringTicks - prior < Self.separation else { return false }
        } else if record.ringTicks != start { return false }
        prior = record.ringTicks
        let bytes = record.bytes
        guard !bytes.isEmpty, bytes.count * 2 == record.payloadHex.count else { partial = true; return false }
        var i = 0
        while i < bytes.count {
            let code = bytes[i]
            i += 1
            if code == 128 {
                guard i+3 <= bytes.count else { partial = true; return false }
                let raw = Int(bytes[i]) | Int(bytes[i+1]) << 8 | Int(bytes[i+2]) << 16
                samples.append(raw >= 0x800000 ? raw - 0x1000000 : raw)
                i += 3
            } else if let last = samples.last {
                samples.append(last + Int(Int8(bitPattern: code)))
            } else {
                partial = true
            }
        }
        return true
    }
}
