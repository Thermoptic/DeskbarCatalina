import AppKit

/// WinDock: the icon set for Quick Commands. Every icon is a small line drawing on a 16 x 16
/// grid (y up), stored as text so it compiles fast and draws as a template image that takes
/// the taskbar's colour, like the volume and network icons in the tray.
///
/// Shape syntax, shapes separated by ";":
///   L x1 y1 x2 y2        line            P x y x y ...   polyline (c = closed, f = filled)
///   C cx cy r            circle          E cx cy rx ry   ellipse
///   R x y w h r          rounded rect    A cx cy r a0 a1 arc, degrees, counter-clockwise
/// Flags anywhere in a shape: f = filled, c = closed, wN = line width (default 1.4).
/// (Generated from work/gen_icons.py, which also renders a preview sheet.)
struct QuickCommandIconDefinition {
    let id: String
    let title: String
    let spec: String
}

enum QuickCommandIcons {
    static let all: [QuickCommandIconDefinition] = [
        QuickCommandIconDefinition(id: "bolt", title: "Lightning", spec: "P f c 9.5 14.5 3.5 8 7.5 8 6.5 1.5 12.5 8.5 8.5 8.5"),
        QuickCommandIconDefinition(id: "terminal", title: "Terminal", spec: "R 1.5 2.5 13 11 2; P 4 10 7 8 4 6; L 8.5 5.8 11.5 5.8"),
        QuickCommandIconDefinition(id: "globe", title: "Globe", spec: "C 8 8 6.2; L 1.8 8 14.2 8; E 8 8 2.8 6.2"),
        QuickCommandIconDefinition(id: "folder", title: "Folder", spec: "P c 1.5 3 1.5 12.5 6 12.5 7.5 11 14.5 11 14.5 3"),
        QuickCommandIconDefinition(id: "document", title: "Document", spec: "P c 3.5 1.5 3.5 14.5 9.5 14.5 12.5 11.5 12.5 1.5; P 9.5 14.5 9.5 11.5 12.5 11.5; L 5.5 8 10.5 8; L 5.5 5.5 10.5 5.5"),
        QuickCommandIconDefinition(id: "star", title: "Star", spec: "P c f 8.00 15.00 6.35 10.67 1.72 10.44 5.34 7.53 4.12 3.06 8.00 5.60 11.88 3.06 10.66 7.53 14.28 10.44 9.65 10.67"),
        QuickCommandIconDefinition(id: "heart", title: "Heart", spec: "P c f 8.00 10.15 8.01 10.22 8.04 10.43 8.14 10.75 8.33 11.15 8.62 11.58 9.02 12.00 9.51 12.35 10.09 12.59 10.73 12.71 11.40 12.67 12.06 12.47 12.67 12.13 13.19 11.66 13.59 11.10 13.83 10.46 13.92 9.78 13.83 9.09 13.59 8.40 13.19 7.73 12.67 7.08 12.06 6.47 11.40 5.87 10.73 5.30 10.09 4.75 9.51 4.21 9.02 3.71 8.62 3.24 8.33 2.83 8.14 2.49 8.04 2.23 8.01 2.07 8.00 2.01 7.99 2.07 7.96 2.23 7.86 2.49 7.67 2.83 7.38 3.24 6.98 3.71 6.49 4.21 5.91 4.75 5.27 5.30 4.60 5.87 3.94 6.47 3.33 7.08 2.81 7.73 2.41 8.40 2.17 9.09 2.08 9.78 2.17 10.46 2.41 11.10 2.81 11.66 3.33 12.13 3.94 12.47 4.60 12.67 5.27 12.71 5.91 12.59 6.49 12.35 6.98 12.00 7.38 11.58 7.67 11.15 7.86 10.75 7.96 10.43 7.99 10.22"),
        QuickCommandIconDefinition(id: "trash", title: "Trash", spec: "L 2.5 12.5 13.5 12.5; P 6 12.5 6 14 10 14 10 12.5; P 4 12.5 4.8 2 11.2 2 12 12.5; L 6.5 5 6.5 10; L 9.5 5 9.5 10"),
        QuickCommandIconDefinition(id: "refresh", title: "Refresh", spec: "A 8 8 5.4 60 330 w1.5; P f c 13.98 7.55 14.75 4.10 10.60 6.50"),
        QuickCommandIconDefinition(id: "power", title: "Power", spec: "A 8 8 5.6 120 420 w1.5; L 8 8.5 8 14.5 w1.6"),
        QuickCommandIconDefinition(id: "lock", title: "Lock", spec: "R 3 1.5 10 7.5 1.5; A 8 9 3 0 180; C 8 5.3 1 f"),
        QuickCommandIconDefinition(id: "moon", title: "Moon", spec: "P c f 7.98 14.29 7.29 14.29 6.61 14.22 5.94 14.08 5.29 13.86 4.67 13.58 4.09 13.23 3.54 12.82 3.04 12.35 2.60 11.83 2.21 11.27 1.89 10.66 1.64 10.03 1.45 9.37 1.34 8.70 1.30 8.01 1.34 7.33 1.44 6.66 1.63 6.00 1.88 5.36 2.20 4.76 2.58 4.19 3.02 3.67 3.52 3.20 4.06 2.79 4.65 2.43 5.27 2.15 5.92 1.93 6.58 1.78 7.26 1.71 7.95 1.71 8.63 1.78 9.29 1.93 9.94 2.15 10.56 2.44 11.15 2.79 11.69 3.21 12.18 3.68 12.62 4.20 13.01 4.77 13.33 5.37 12.97 5.17 12.59 5.00 12.21 4.85 11.81 4.74 11.41 4.66 11.00 4.62 10.59 4.60 10.18 4.62 9.77 4.67 9.37 4.75 8.97 4.86 8.59 5.01 8.21 5.18 7.86 5.38 7.52 5.61 7.19 5.87 6.89 6.15 6.62 6.46 6.37 6.78 6.14 7.12 5.94 7.49 5.78 7.86 5.64 8.25 5.53 8.64 5.45 9.05 5.41 9.46 5.40 9.87 5.42 10.28 5.48 10.69 5.56 11.09 5.68 11.48 5.83 11.87 6.01 12.24 6.21 12.59 6.45 12.93 6.71 13.25 6.99 13.55 7.30 13.82 7.63 14.07"),
        QuickCommandIconDefinition(id: "sun", title: "Sun", spec: "C 8 8 3; L 12.90 8.00 15.00 8.00; L 11.46 11.46 12.95 12.95; L 8.00 12.90 8.00 15.00; L 4.54 11.46 3.05 12.95; L 3.10 8.00 1.00 8.00; L 4.54 4.54 3.05 3.05; L 8.00 3.10 8.00 1.00; L 11.46 4.54 12.95 3.05"),
        QuickCommandIconDefinition(id: "cloud", title: "Cloud", spec: "C 5 7 3 f; C 9.2 8.6 3.8 f; C 12 6.3 2.6 f; R 3.5 3.5 10 5.3 2.6 f"),
        QuickCommandIconDefinition(id: "music", title: "Music", spec: "C 4.5 3.5 2 f; C 11 2.5 2 f; L 6.5 3.5 6.5 12.5; L 13 2.5 13 11.5; P f c 6.5 12.5 13 11.2 13 14 6.5 15.3"),
        QuickCommandIconDefinition(id: "gear", title: "Settings", spec: "P c 12.90 7.01 14.65 7.20 14.65 8.80 12.90 8.99 12.17 10.76 13.27 12.14 12.14 13.27 10.76 12.17 8.99 12.90 8.80 14.65 7.20 14.65 7.01 12.90 5.24 12.17 3.86 13.27 2.73 12.14 3.83 10.76 3.10 8.99 1.35 8.80 1.35 7.20 3.10 7.01 3.83 5.24 2.73 3.86 3.86 2.73 5.24 3.83 7.01 3.10 7.20 1.35 8.80 1.35 8.99 3.10 10.76 3.83 12.14 2.73 13.27 3.86 12.17 5.24; C 8 8 2.2"),
        QuickCommandIconDefinition(id: "bell", title: "Bell", spec: "A 8 9 4.5 0 180; L 3.5 9 2.5 4; L 12.5 9 13.5 4; L 2.5 4 13.5 4; C 8 2 1.1 f; L 8 13.5 8 14.8"),
        QuickCommandIconDefinition(id: "bookmark", title: "Bookmark", spec: "P c 4 1.5 4 14.5 12 14.5 12 1.5 8 5.2"),
        QuickCommandIconDefinition(id: "home", title: "Home", spec: "P 1.5 7.5 8 14 14.5 7.5; P 3.5 8.8 3.5 1.5 12.5 1.5 12.5 8.8; P 6.5 1.5 6.5 5.5 9.5 5.5 9.5 1.5"),
        QuickCommandIconDefinition(id: "mail", title: "Mail", spec: "R 1.5 3 13 10 1.5; P 1.8 12.3 8 7 14.2 12.3"),
        QuickCommandIconDefinition(id: "search", title: "Search", spec: "C 7 7 4.6; L 10.3 10.3 14 14 w2"),
        QuickCommandIconDefinition(id: "code", title: "Code", spec: "P 5.5 11 2 8 5.5 5; P 10.5 11 14 8 10.5 5; L 9 13 7 3"),
        QuickCommandIconDefinition(id: "rocket", title: "Rocket", spec: "P c 8 15 5.5 10 5.5 4.5 10.5 4.5 10.5 10; C 8 9 1.1 f; P 5.5 7.5 3.5 3.5 5.5 4.5; P 10.5 7.5 12.5 3.5 10.5 4.5; P 7 4.5 8 1.5 9 4.5"),
        QuickCommandIconDefinition(id: "flag", title: "Flag", spec: "L 3.5 1.5 3.5 14.5; P c f 3.5 14 13 11.2 3.5 8.4"),
        QuickCommandIconDefinition(id: "key", title: "Key", spec: "C 4.8 8 3.2; L 8 8 14 8; L 12 8 12 5.3; L 14 8 14 6"),
        QuickCommandIconDefinition(id: "wifi", title: "Wi-Fi", spec: "A 8 2.5 3.6 48 132; A 8 2.5 6.8 45 135; A 8 2.5 10 43 137; C 8 2.5 1.1 f"),
        QuickCommandIconDefinition(id: "download", title: "Download", spec: "L 8 14 8 5.5; P 4.5 8.5 8 5.2 11.5 8.5; L 2.5 2.5 13.5 2.5"),
        QuickCommandIconDefinition(id: "upload", title: "Upload", spec: "L 8 5 8 13.5; P 4.5 10.5 8 14 11.5 10.5; L 2.5 2.5 13.5 2.5"),
        QuickCommandIconDefinition(id: "clipboard", title: "Clipboard", spec: "R 3 1.5 10 12 1.5; R 5.5 12 5 2.8 1; L 5.5 8 10.5 8; L 5.5 5.5 9.5 5.5"),
        QuickCommandIconDefinition(id: "play", title: "Play", spec: "P c f 4.8 2.5 4.8 13.5 13 8"),
        QuickCommandIconDefinition(id: "bug", title: "Bug", spec: "E 8 7.2 3 4.3; C 8 12.6 1.7; L 5 9 2.5 10.5; L 5 7 2 7; L 5 5 2.5 3.5; L 11 9 13.5 10.5; L 11 7 14 7; L 11 5 13.5 3.5; L 7 14 6 15.2; L 9 14 10 15.2"),
        QuickCommandIconDefinition(id: "coffee", title: "Coffee", spec: "P 2.5 11 3.5 3 10.5 3 11.5 11; L 2.5 11 11.5 11; A 11.3 7.3 2.4 -90 90; L 2 1.6 12.5 1.6; L 5.5 12.8 5.5 14.5; L 8 12.8 8 14.5"),
        QuickCommandIconDefinition(id: "bulb", title: "Idea", spec: "C 8 9 4.6; P 6 4.4 6 2.6 10 2.6 10 4.4; L 6.6 1.4 9.4 1.4; P 6.3 7 8 9 9.7 7"),
        QuickCommandIconDefinition(id: "plane", title: "Send", spec: "P c 1.5 8 14.5 14 11.5 2 7.5 6; L 7.5 6 14.5 14"),
        QuickCommandIconDefinition(id: "eye", title: "Eye", spec: "E 8 8 6.6 4.2; C 8 8 1.9 f"),
        QuickCommandIconDefinition(id: "tag", title: "Tag", spec: "P c 2 14 2 8.6 8 2.6 13.6 8 8.2 14; C 5 11.2 1 f"),
        QuickCommandIconDefinition(id: "smile", title: "Smile", spec: "C 8 8 6.2; C 5.6 9.6 0.8 f; C 10.4 9.6 0.8 f; A 8 8 3.6 205 335"),
        QuickCommandIconDefinition(id: "hexagon", title: "Hexagon", spec: "P c 8.00 14.60 2.28 11.30 2.28 4.70 8.00 1.40 13.72 4.70 13.72 11.30; C 8 8 1.6 f"),
        QuickCommandIconDefinition(id: "plus", title: "Plus", spec: "L 8 3 8 13 w1.8; L 3 8 13 8 w1.8"),
        QuickCommandIconDefinition(id: "chat", title: "Chat", spec: "P c 2 13.5 14 13.5 14 5.5 7 5.5 4 2.5 4.2 5.5 2 5.5; L 5 10 11 10; L 5 8 9 8"),
        QuickCommandIconDefinition(id: "calendar", title: "Calendar", spec: "R 2 2 12 11.5 1.5; L 2 10 14 10; L 5 12.2 5 14.8; L 11 12.2 11 14.8"),
        QuickCommandIconDefinition(id: "shield", title: "Shield", spec: "P c 8 14.5 2.5 12.5 2.5 7.5 8 1.5 13.5 7.5 13.5 12.5; P 5.5 8 7.4 6 10.6 9.6"),
        QuickCommandIconDefinition(id: "drive", title: "Drive", spec: "R 1.5 4 13 8 2; C 11.5 8 1 f; L 4 8 8 8"),
        QuickCommandIconDefinition(id: "pin", title: "Pin", spec: "C 8 9.6 3.4; P 4.8 7.8 8 1.5 11.2 7.8; C 8 9.6 1.1 f")
    ]

    static let defaultID = "bolt"

    static func definition(for id: String) -> QuickCommandIconDefinition {
        if let found = all.first(where: { $0.id == id }) {
            return found
        }
        return all[0]
    }

    /// A template image (drawn in black, tinted by the button) at the given point size.
    static func image(id: String, size: CGFloat = 16) -> NSImage {
        let spec = definition(for: id).spec
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            NSColor.black.set()
            let context = NSAffineTransform()
            context.scale(by: rect.width / 16)
            context.concat()
            QuickCommandIcons.draw(spec: spec)
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func draw(spec: String) {
        for shapeText in spec.split(separator: ";") {
            let tokens = shapeText.split(separator: " ").map { String($0) }
            guard let op = tokens.first else {
                continue
            }
            var numbers: [CGFloat] = []
            var filled = false
            var closed = false
            var width: CGFloat = 1.4
            for token in tokens.dropFirst() {
                if token == "f" {
                    filled = true
                } else if token == "c" {
                    closed = true
                } else if token.hasPrefix("w"), let value = Double(token.dropFirst()) {
                    width = CGFloat(value)
                } else if let value = Double(token) {
                    numbers.append(CGFloat(value))
                }
            }
            let path = NSBezierPath()
            path.lineWidth = width
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            switch op {
            case "L":
                guard numbers.count >= 4 else {
                    continue
                }
                path.move(to: NSPoint(x: numbers[0], y: numbers[1]))
                path.line(to: NSPoint(x: numbers[2], y: numbers[3]))
            case "P":
                guard numbers.count >= 4 else {
                    continue
                }
                path.move(to: NSPoint(x: numbers[0], y: numbers[1]))
                var index = 2
                while index + 1 < numbers.count {
                    path.line(to: NSPoint(x: numbers[index], y: numbers[index + 1]))
                    index += 2
                }
                if closed {
                    path.close()
                }
            case "C":
                guard numbers.count >= 3 else {
                    continue
                }
                let radius = numbers[2]
                path.appendOval(in: NSRect(x: numbers[0] - radius, y: numbers[1] - radius, width: radius * 2, height: radius * 2))
            case "E":
                guard numbers.count >= 4 else {
                    continue
                }
                path.appendOval(in: NSRect(x: numbers[0] - numbers[2], y: numbers[1] - numbers[3], width: numbers[2] * 2, height: numbers[3] * 2))
            case "R":
                guard numbers.count >= 4 else {
                    continue
                }
                let radius = numbers.count > 4 ? numbers[4] : 0
                path.appendRoundedRect(NSRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3]), xRadius: radius, yRadius: radius)
            case "A":
                guard numbers.count >= 5 else {
                    continue
                }
                path.appendArc(
                    withCenter: NSPoint(x: numbers[0], y: numbers[1]),
                    radius: numbers[2],
                    startAngle: numbers[3],
                    endAngle: numbers[4],
                    clockwise: false
                )
            default:
                continue
            }
            if filled {
                path.fill()
            }
            if !filled || op == "L" || op == "A" {
                path.stroke()
            }
        }
    }
}
