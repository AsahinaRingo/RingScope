import Combine
import UIKit
import UserNotifications

// All UI and Bluetooth callbacks enter on the main queue. Never ask for
// permission from a background wake, or notify from an archived battery level.
final class BatteryAlerts: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = BatteryAlerts()
    private let center = UNUserNotificationCenter.current()
    private let identifier = "RingScope.low-battery"
    private var requesting = false
    private var sending = false
    private var pending: (id: Data, level: Int)?
    @Published private(set) var enabled = !UserDefaults.standard.bool(forKey: "batteryAlertsOff")
    @Published private(set) var permission: UNAuthorizationStatus?
    @Published private(set) var refresh = UIApplication.shared.backgroundRefreshStatus

    func setEnabled(_ on: Bool) {
        enabled = on
        UserDefaults.standard.set(!on, forKey: "batteryAlertsOff")
        if on { foreground() }
        else { pending = nil; clear() }
    }

    func foreground() {
        refresh = UIApplication.shared.backgroundRefreshStatus
        guard !requesting, BackgroundSync.hardware != nil else { return }
        requesting = true
        Task { @MainActor in
            var status = await center.notificationSettings().authorizationStatus
            if enabled && status == .notDetermined && UIApplication.shared.applicationState == .active {
                _ = try? await center.requestAuthorization(options: [.alert, .sound])
                status = await center.notificationSettings().authorizationStatus
            }
            permission = status
            requesting = false
            SyncTrace.record("Notifications \(status.rawValue), app refresh \(refresh == .available ? "available" : "unavailable"), low power \(ProcessInfo.processInfo.isLowPowerModeEnabled)")
            deliverIfNeeded()
        }
    }

    func observe(_ level: Int, ring: Data) {
        guard ring == BackgroundSync.hardware, (0...100).contains(level) else { return }
        let action = BatteryThreshold(ring: ring).observe(level, enabled: enabled)
        pending = action == .notify ? (ring, level) : nil
        if action == .clear { clear() }
        deliverIfNeeded()
    }

    private func deliverIfNeeded() {
        guard pending != nil, enabled, !sending, !requesting else { return }
        sending = true
        Task { @MainActor in
            defer { sending = false }
            let status = await center.notificationSettings().authorizationStatus
            permission = status
            guard status == .authorized || status == .provisional || status == .ephemeral,
                  let reading = pending, reading.id == BackgroundSync.hardware, enabled else {
                pending = nil
                return
            }
            let content = UNMutableNotificationContent()
            content.title = "Ring battery low"
            content.body = "Your Oura Ring is at \(reading.level)%. Place it on the charger."
            content.sound = .default
            do {
                try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: nil))
                guard pending?.id == reading.id, enabled else { return clear() }
                BatteryThreshold(ring: reading.id).submitted()
            } catch { SyncTrace.record("Could not schedule battery alert") }
            pending = nil
        }
    }

    private func clear() {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completion: @escaping (UNNotificationPresentationOptions) -> Void) {
        completion([.banner, .list, .sound])
    }
}
