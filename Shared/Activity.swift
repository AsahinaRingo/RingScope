import Foundation

enum Metric: String, Identifiable, CaseIterable {
    case heart = "Heart rate", workout = "Workouts", walk = "Walking", sleep = "Sleep"
    case oxygen = "Blood oxygen", optical = "Optical pulse"
    case movement = "Movement", temperature = "Temperature", device = "Battery", sensors = "Other sensors", all = "Raw records"
    var id: String { rawValue }
    static let dashboardGroups: [(String,[Metric])] = [
        ("Activity", [.walk,.workout,.movement]),
        ("Overnight", [.sleep,.oxygen,.optical]),
        ("Ring", [.temperature,.device,.sensors])
    ]
    static var navigation: [Metric] { [.heart] + dashboardGroups.flatMap { $0.1 } }
    var activityName: String? {
        switch self {
        case .workout: return "workout"
        case .walk: return "walk"
        default: return nil
        }
    }
    var explainer: String {
        switch self {
        case .heart: return "The ring records at intervals. A gap means there were no usable readings."
        case .temperature: return "Check the pattern over time. Readings from the charger and your finger can differ."
        case .movement: return "Movement and estimated metabolic activity come from separate records."
        case .device: return "The battery log starts when you first sync this version."
        case .oxygen: return "Oxygen sensing during sleep."
        case .optical: return "Short optical pulse recordings from your ring."
        case .sensors: return "Optical and oxygen sensor records are saved as received."
        case .workout: return "The ring may report workout markers, intensity and heart rate when it detects exercise. A marker alone does not confirm a full workout."
        case .walk: return "Steps are estimated from activity on the ring."
        case .sleep: return "Wear your ring overnight and sync in the morning. Sleep signals include motion, temperature and pulse. A bedtime window can include time awake."
        case .all: return "Original sensor payloads with the ring’s relative timestamps. Each tick is one tenth of a second."
        }
    }
    var signals: [Signal] {
        switch self {
        case .heart: return [.pulse,.nightPulse,.variability]
        case .walk: return [.steps]
        case .workout: return [.exertion,.workoutPulse,.exercise]
        case .sleep: return [.bedtime,.nightPulse,.breathing,.variability,.oxygen,.nightMovement]
        case .movement: return [.motion,.activity]
        case .temperature: return [.temperature]
        case .oxygen: return [.oxygen]
        case .optical: return [.optical]
        case .sensors: return [.sessions]
        case .device: return [.charge]
        case .all: return [.captures,.sessions]
        }
    }
    func includes(_ event: SensorRecord) -> Bool {
        switch self {
        case .heart: return [0x44,0x5d,0x60,0x6a,0x71,0x80].contains(event.type)
        case .workout: return event.category == "Workout"
        case .walk: return [0x47,0x50,0x6b,0x7e,0x7f].contains(event.type)
        case .sleep: return ["Bedtime","Sleep signals"].contains(event.category)
        case .temperature: return [0x46,0x69,0x75].contains(event.type)
        case .movement: return [0x47,0x50,0x6b,0x66].contains(event.type)
        case .device: return false
        case .oxygen: return event.category == "Oxygen sensing"
        case .optical: return event.type == 0x81
        case .sensors: return ["Ambient","Optical","Oxygen sensing","Feature session","On demand"].contains(event.category)
        case .all: return true
        }
    }
}

struct ActivityLog: Identifiable, Equatable {
    let kind: Metric
    let start: Date
    let firstBoundary: UInt32
    let end: Date?
    let lastBoundary: UInt32?
    var id: Date { start }
    var label: String { kind == .walk ? "Walk" : "Workout" }
    func includes(_ event: SensorRecord) -> Bool {
        event.ringTicks > firstBoundary && event.ringTicks <= (lastBoundary ?? .max)
    }
}

extension SensorRecord {
    var medianBPM: Int? {
        let rates = heartRates.sorted()
        guard !rates.isEmpty else { return nil }
        return (rates[(rates.count-1)/2] + rates[rates.count/2] + 1)/2
    }

    static func gaitWindows(_ records: [SensorRecord]) -> Int {
        let second = Set(records.lazy.filter { $0.type == 0x7f && $0.payloadHex.count == 28 }.map(\.ringTicks))
        let first = Set(records.lazy.filter { $0.type == 0x7e && $0.payloadHex.count == 28 }.map(\.ringTicks))
        return first.filter { $0 < .max && second.contains($0+1) }.count
    }

    static func export(_ records: [SensorRecord], readings: [HeartReading], epoch: TimeInterval? = nil) -> String {
        var lines = ["estimated_utc,ring_ticks_100ms,observed_utc,event_type,category,payload_hex,bpm_values"]
        for item in records {
            let tag = String(format: "0x%02X", item.type)
            let samples = item.heartRates.map(String.init).joined(separator: " ")
            let stamp = epoch.map { Date(timeIntervalSince1970: $0+Double(item.ringTicks)/10).ISO8601Format(Date.ISO8601FormatStyle(includingFractionalSeconds: true)) } ?? ""
            lines.append("\(stamp),\(item.ringTicks),,\(tag),\(item.category),0x\(item.payloadHex),\(samples)")
        }
        for reading in readings {
            lines.append(",,\(reading.observed.ISO8601Format()),cached,\(reading.feature.label),0x\(reading.hex),\(reading.bpm)")
        }
        return lines.joined(separator: "\n")
    }
}
