import Foundation

enum StatusBarInteraction: Equatable, Sendable {
    case togglePopover
    case showContextMenu
    case playPause
    case previous
    case next
    case ignored

    static func resolve(buttonNumber: Int) -> StatusBarInteraction {
        switch buttonNumber {
        case 0: .togglePopover
        case 1: .showContextMenu
        case 2: .playPause
        // AppKit uses zero-based numbering: physical mouse buttons 4 and 5
        // arrive as buttonNumber 3 and 4 on standard drivers.
        case 3: .previous
        case 4: .next
        default: .ignored
        }
    }
}
