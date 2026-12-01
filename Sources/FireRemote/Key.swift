import AppKit

/// A button on the remote.
enum Key {
    case up, down, left, right, select
    case back, home, menu
    case rewind, playPause, fastForward
    case volumeDown, mute, volumeUp
    case guide, power

    /// How the stick takes a button: pressed and let go as two events, so
    /// that holding means something; or as a single order, which for volume
    /// is given again and again while the button is down.
    enum Touch { case held, once, repeated }

    var touch: Touch {
        switch self {
        case .volumeDown, .volumeUp: .repeated
        case .mute, .guide, .power: .once
        default: .held
        }
    }
}

/// An app on the stick that can be started from here.
struct TVApp: Identifiable, Equatable {
    let id: String
    let name: String
}

extension Key {
    /// The button a laptop key stands for, if any. Power has none, on purpose.
    init?(event: NSEvent) {
        switch event.keyCode {
        case 126: self = .up
        case 125: self = .down
        case 123: self = .left
        case 124: self = .right
        case 36, 76: self = .select
        case 51, 53: self = .back
        case 49: self = .playPause
        default:
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "h": self = .home
            case "m": self = .menu
            case "g": self = .guide
            case "[": self = .rewind
            case "]": self = .fastForward
            case "-": self = .volumeDown
            case "=": self = .volumeUp
            case "0": self = .mute
            default: return nil
            }
        }
    }

    var symbol: String {
        switch self {
        case .up: "chevron.up"
        case .down: "chevron.down"
        case .left: "chevron.left"
        case .right: "chevron.right"
        case .select: "circle.fill"
        case .back: "arrow.uturn.backward"
        case .home: "house.fill"
        case .menu: "line.3.horizontal"
        case .rewind: "backward.fill"
        case .playPause: "playpause.fill"
        case .fastForward: "forward.fill"
        case .volumeDown: "speaker.wave.1.fill"
        case .mute: "speaker.slash.fill"
        case .volumeUp: "speaker.wave.3.fill"
        case .guide: "tv"
        case .power: "power"
        }
    }

    /// What the button does and the laptop key that does the same.
    var hint: String {
        switch self {
        case .up: "Up (↑)"
        case .down: "Down (↓)"
        case .left: "Left (←)"
        case .right: "Right (→)"
        case .select: "Select (return)"
        case .back: "Back (delete or esc)"
        case .home: "Home (H)"
        case .menu: "Menu (M)"
        case .rewind: "Rewind ([)"
        case .playPause: "Play or pause (space)"
        case .fastForward: "Fast forward (])"
        case .volumeDown: "Volume down (-)"
        case .mute: "Mute (0)"
        case .volumeUp: "Volume up (=)"
        case .guide: "TV guide (G)"
        case .power: "Power"
        }
    }
}
