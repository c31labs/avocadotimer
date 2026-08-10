import Foundation

func bigEndianBytes(_ value: UInt32) -> [UInt8] {
    let number = value.bigEndian
    return withUnsafeBytes(of: number) { Array($0) }
}

let inputDirectory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let outputURL = URL(fileURLWithPath: CommandLine.arguments[2])

let resources: [(String, String)] = [
    ("icp4", "icon_16x16.png"),
    ("icp5", "icon_32x32.png"),
    ("icp6", "icon_32x32@2x.png"),
    ("ic07", "icon_128x128.png"),
    ("ic08", "icon_256x256.png"),
    ("ic09", "icon_512x512.png"),
    ("ic10", "icon_512x512@2x.png")
]

var elements = Data()
for (type, filename) in resources {
    let data = try Data(contentsOf: inputDirectory.appendingPathComponent(filename))
    elements.append(type.data(using: .ascii)!)
    elements.append(contentsOf: bigEndianBytes(UInt32(data.count + 8)))
    elements.append(data)
}

var file = Data("icns".utf8)
file.append(contentsOf: bigEndianBytes(UInt32(elements.count + 8)))
file.append(elements)
try file.write(to: outputURL)
