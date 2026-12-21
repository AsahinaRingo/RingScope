import Foundation

// Save only whether this ring has already been reported low. A skipped or
// denied notification can be retried on the next genuine battery response.
struct BatteryThreshold {
    static let percent = 20
    private let defaults: UserDefaults
    private let key: String

    init(ring: Data, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        key = "reportedLowBattery." + ring.base64EncodedString()
    }

    enum Action { case ignore, notify, clear }

    func observe(_ level: Int, enabled: Bool) -> Action {
        guard (0...100).contains(level) else { return .ignore }
        let reported = defaults.bool(forKey: key)
        if level > Self.percent {
            guard reported else { return .ignore }
            defaults.removeObject(forKey: key)
            return .clear
        }
        return enabled && !reported ? .notify : .ignore
    }

    func submitted() { defaults.set(true, forKey: key) }
}
