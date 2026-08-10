import AppKit

let size = 1024
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()

let ink = NSColor(calibratedRed: 0.067, green: 0.082, blue: 0.18, alpha: 1)
let panel = NSColor(calibratedRed: 0.106, green: 0.13, blue: 0.26, alpha: 1)
let lime = NSColor(calibratedRed: 0.72, green: 0.94, blue: 0.24, alpha: 1)
let green = NSColor(calibratedRed: 0.34, green: 0.79, blue: 0.37, alpha: 1)
let deep = NSColor(calibratedRed: 0.15, green: 0.53, blue: 0.35, alpha: 1)
let pit = NSColor(calibratedRed: 0.95, green: 0.56, blue: 0.23, alpha: 1)
let cream = NSColor(calibratedRed: 1, green: 0.95, blue: 0.76, alpha: 1)
let pink = NSColor(calibratedRed: 1, green: 0.37, blue: 0.62, alpha: 1)
let cyan = NSColor(calibratedRed: 0.30, green: 0.89, blue: 0.91, alpha: 1)

ink.setFill()
NSBezierPath(rect: NSRect(x: 0, y: 0, width: size, height: size)).fill()

panel.setFill()
NSBezierPath(rect: NSRect(x: 70, y: 70, width: 884, height: 884)).fill()
pink.setStroke()
let border = NSBezierPath(rect: NSRect(x: 70, y: 70, width: 884, height: 884))
border.lineWidth = 24
border.stroke()
cyan.setStroke()
let innerBorder = NSBezierPath(rect: NSRect(x: 104, y: 104, width: 816, height: 816))
innerBorder.lineWidth = 12
innerBorder.stroke()

let bodyBounds: [(Int, Int)] = [
    (-1, -1), (-1, -1), (-1, -1),
    (11, 13), (10, 14), (9, 15), (8, 16), (8, 16),
    (7, 17), (6, 18), (6, 18), (5, 19), (5, 19),
    (4, 20), (4, 20), (3, 21), (3, 21), (2, 22),
    (2, 22), (2, 22), (2, 22), (3, 21), (3, 21),
    (4, 20), (4, 20), (5, 19), (6, 18), (8, 16),
    (10, 14)
]

func rgb(_ value: UInt32) -> NSColor {
    NSColor(
        calibratedRed: CGFloat((value >> 16) & 0xff) / 255,
        green: CGFloat((value >> 8) & 0xff) / 255,
        blue: CGFloat(value & 0xff) / 255,
        alpha: 1
    )
}

func bodyRange(row: Int) -> ClosedRange<Int>? {
    guard bodyBounds.indices.contains(row), bodyBounds[row].0 >= 0 else { return nil }
    return bodyBounds[row].0...bodyBounds[row].1
}

func isBody(row: Int, column: Int) -> Bool {
    bodyRange(row: row)?.contains(column) == true
}

func leafRange(row: Int) -> ClosedRange<Int>? {
    switch row {
    case 0: return 14...16
    case 1: return 13...16
    case 2: return 12...15
    case 3: return 12...14
    default: return nil
    }
}

func pixelColour(row: Int, column: Int) -> NSColor? {
    if let leaf = leafRange(row: row), leaf.contains(column), !isBody(row: row, column: column) {
        let edge = column == leaf.lowerBound || column == leaf.upperBound || row == 0
        return edge ? rgb(0x14534C) : (column >= 15 ? rgb(0x35A967) : rgb(0x62D766))
    }

    guard let range = bodyRange(row: row), range.contains(column) else { return nil }
    let boundary = !isBody(row: row - 1, column: column)
        || !isBody(row: row + 1, column: column)
        || !isBody(row: row, column: column - 1)
        || !isBody(row: row, column: column + 1)
    let edgeDepth = min(column - range.lowerBound, range.upperBound - column)

    var colour: NSColor
    if boundary {
        colour = rgb(0x123F46)
    } else if edgeDepth == 1 {
        colour = column > 12 ? rgb(0x248857) : rgb(0x3DBD62)
    } else if column >= 18 {
        colour = rgb(0x79D747)
    } else if column <= 8 && row <= 20 && (row + column) % 3 != 0 {
        colour = rgb(0xD4F84F)
    } else {
        colour = rgb(0xB7ED3D)
    }

    let dx = Double(column) - 12
    let dy = Double(row) - 20
    let pitDistance = (dx * dx) / 43 + (dy * dy) / 28
    if pitDistance <= 1 {
        if pitDistance > 0.70 {
            colour = rgb(0xA94A34)
        } else if dx <= -2.5 && dy <= -1 {
            colour = rgb(0xFFC660)
        } else if dx >= 3 || dy >= 3 {
            colour = rgb(0xD96A36)
        } else {
            colour = rgb(0xF29A3F)
        }
    }

    if row == 13 && (column == 9 || column == 10 || column == 15 || column == 16) {
        colour = ink
    }
    if row == 15 && (column == 7 || column == 17) {
        colour = pink.withAlphaComponent(0.82)
    }

    return colour
}

let columns = 25
let rows = 29
let pixel: CGFloat = 26
let artWidth = pixel * CGFloat(columns)
let artHeight = pixel * CGFloat(rows)
let startX = (CGFloat(size) - artWidth) / 2
let startY = (CGFloat(size) - artHeight) / 2

for row in 0..<rows {
    for column in 0..<columns {
        guard let fill = pixelColour(row: row, column: column) else { continue }
        fill.setFill()
        let x = startX + CGFloat(column) * pixel
        let y = CGFloat(size) - startY - CGFloat(row + 1) * pixel
        NSBezierPath(rect: NSRect(x: x, y: y, width: pixel + 1, height: pixel + 1)).fill()
    }
}

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Could not render the app icon")
}

try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
