import Foundation

/// A conservative walking-equivalent estimate, not a direct sensor reading.
/// Ring 4 provides paired gait features and separate ~30 second motion summaries.
/// The gait packets establish coverage. Their number never determines the total.
enum StepEstimate {
    // One activity packet can arrive up to 13 minutes after its first
    // minute. Include an extra minute for neighboring motion records.
    static let context: Int64 = 14 * 600

    // CADENCE-Adults' moderate-to-vigorous walking thresholds are a prior
    // for pace, not a direct cadence measurement or an individual fit.
    static func cadence(met: Double?) -> Double {
        guard let met else { return 100 }
        return 100 + min(30, max(0, (met - 3) * 10))
    }

    // A counted walk calibrates how much of a stride this ring's motion
    // summaries capture. Taper the correction outside the reference pace.
    struct Calibration {
        let measured: Int
        let baseline: Int
        let activity: Double
        func factor(for met: Double?) -> Double {
            guard let met, met >= 3, met < 6, baseline > 0 else { return 1 }
            let weight = max(0, 1 - abs(met - activity))
            let ratio = min(1.4, max(0.7, Double(measured)/Double(baseline)))
            return 1 + weight * (ratio - 1)
        }
    }

    static func windows(in records: [SensorRecord], calibration: Calibration? = nil) -> [UInt32:Int] {
        evaluate(records, calibration: calibration).steps
    }

    static func evaluate(_ records: [SensorRecord], calibration: Calibration? = nil)
        -> (steps: [UInt32:Int], activity: [UInt32:Double]) {
        var first = Set<UInt32>(), second = Set<UInt32>()
        var seconds = [UInt32: Int]()
        var minutes = [Int64: Double]()
        for item in records {
            let tick = item.ringTicks
            switch item.type {
            case 0x7e, 0x7f:
                guard item.payloadHex.count == 28, item.bytes.count == 14 else { continue }
                if item.type == 0x7e { first.insert(tick) } else { second.insert(tick) }
            case 0x50:
                // The last sample corresponds to the packet end on this Ring
                // 4. A missing bin keeps its position in the minute sequence.
                let bytes = item.bytes
                guard (2...14).contains(bytes.count), item.payloadHex.count == bytes.count * 2 else { continue }
                for (offset, raw) in bytes.dropFirst().reversed().enumerated() where raw > 0 && raw != 255 {
                    let end = Int64(tick) - Int64(offset * 600)
                    let met = raw < 128 ? Double(raw)/10 : 12.8 + Double(raw-128)/5
                    minutes[end] = min(met, minutes[end] ?? met)
                }
            case 0x47:
                let b = item.bytes
                guard (5...6).contains(b.count), b.count * 2 == item.payloadHex.count,
                      b.dropFirst(4).allSatisfy({ $0 & 64 == 0 }) else { continue }
                let motion = Int(b[0] & 31)
                let active = Int(b[4] & 63)
                guard motion <= 30, active <= 30 else { continue }
                // Limit duration to the time corroborated by both fields.
                // Prefer the smaller value for conflicting copies at a tick.
                seconds[tick] = min(seconds[tick] ?? 30, motion, active)
            default: continue
            }
        }

        let gait = first.filter { $0 < .max && second.contains($0 + 1) }.sorted()
        let ends = minutes.keys.sorted()
        var estimates = [UInt32: Int]()
        var levels = [UInt32:Double]()
        var index = 0, minute = 0
        var previous: (tick: UInt32, count: Int, firstMatch: Int)?
        for tick in seconds.keys.sorted() {
            // The 30 s motion interval is assigned by its center to a minute
            // ending at or after it. Do not borrow a value across a hole.
            let center = Int64(tick) - 150
            while minute < ends.count && ends[minute] <= center { minute += 1 }
            let met = minute < ends.count && ends[minute] - center <= 600 ? minutes[ends[minute]] : nil
            while index < gait.count && Int64(gait[index]) < Int64(tick) - 150 { index += 1 }
            guard index < gait.count, Int64(gait[index]) <= Int64(tick) + 150,
                  let duration = seconds[tick] else { continue }
            estimates[tick] = 0
            // Use activity to veto sedentary hand motion. Allow short partial
            // windows in active minutes only if corroborated by a neighbor.
            let moderate = (met ?? 0) >= 3
            guard (met ?? 2) >= 1.6, duration >= (moderate ? 10 : 18) else {
                previous = nil
                continue
            }
            levels[tick] = met
            let factor = calibration?.factor(for: met) ?? 1
            let count = min(65, Int((Double(duration) * cadence(met: met) / 60 * factor).rounded()))
            if let prev = previous, (260...340).contains(tick - prev.tick) {
                let distinct = max(prev.firstMatch + 1, index)
                if distinct < gait.count, Int64(gait[distinct]) <= Int64(tick) + 150 {
                    estimates[prev.tick] = prev.count
                    estimates[tick] = count
                }
            }
            previous = (tick, count, index)
        }
        return (estimates, levels)
    }
}
