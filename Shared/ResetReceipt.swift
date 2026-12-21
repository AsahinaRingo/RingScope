import Foundation

// Reset is a normal device operation. Only a success response acknowledges
// the request. Losing the link, even immediately, is inconclusive.
enum ResetReceipt: Equatable {
    case acknowledged
    case denied(Int)
    case authenticationRequired

    init?(_ data: Data) {
        let b = [UInt8](data)
        if b == [0x2f, 2, 0x2f, 1] { self = .authenticationRequired; return }
        guard (3...4).contains(b.count), b[0] == 0x1b, b[1] == b.count - 2 else { return nil }
        let status = Int(b[2]) | (b.count == 4 ? Int(b[3]) << 8 : 0)
        self = status == 0 ? .acknowledged : .denied(status)
    }
}
