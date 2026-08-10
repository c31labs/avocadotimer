import Foundation

enum Waveform {
    case square
    case pulse
    case triangle
    case saw
}

struct ToneEvent {
    let start: Double
    let duration: Double
    let midi: Int
    let waveform: Waveform
    let volume: Double
}

struct Cue {
    let filename: String
    let tempo: Double
    let melody: [Int]
    let bass: [Int]
    let waveform: Waveform
    let finalChord: [Int]
}

extension Data {
    mutating func appendLittleEndian<T: FixedWidthInteger>(_ value: T) {
        var number = value.littleEndian
        Swift.withUnsafeBytes(of: &number) { bytes in
            append(contentsOf: bytes)
        }
    }
}

let cues = [
    Cue(
        filename: "NeonBrawler.wav",
        tempo: 156,
        melody: [60, 63, 67, 70, 67, 72, 75, 79],
        bass: [36, 43, 39, 46],
        waveform: .square,
        finalChord: [60, 67, 72]
    ),
    Cue(
        filename: "GoldenQuest.wav",
        tempo: 132,
        melody: [62, 65, 69, 74, 72, 69, 77, 81],
        bass: [38, 45, 41, 48],
        waveform: .triangle,
        finalChord: [62, 69, 74]
    ),
    Cue(
        filename: "TurboCircuit.wav",
        tempo: 176,
        melody: [64, 71, 76, 71, 79, 76, 83, 88],
        bass: [40, 47, 43, 50],
        waveform: .saw,
        finalChord: [64, 71, 76]
    ),
    Cue(
        filename: "PixelChampion.wav",
        tempo: 150,
        melody: [60, 64, 67, 72, 76, 72, 79, 84],
        bass: [36, 43, 40, 48],
        waveform: .pulse,
        finalChord: [60, 64, 67, 72]
    ),
    Cue(
        filename: "ShadowDojo.wav",
        tempo: 142,
        melody: [57, 60, 64, 67, 64, 69, 72, 76],
        bass: [33, 40, 36, 43],
        waveform: .pulse,
        finalChord: [57, 64, 69]
    )
]

let sampleRate = 22_050
let outputDirectory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

func frequency(for midi: Int) -> Double {
    440 * pow(2, Double(midi - 69) / 12)
}

func oscillator(_ waveform: Waveform, phase: Double) -> Double {
    let fraction = phase - floor(phase)
    switch waveform {
    case .square:
        return fraction < 0.5 ? 1 : -1
    case .pulse:
        return fraction < 0.28 ? 1 : -1
    case .triangle:
        return 1 - 4 * abs(fraction - 0.5)
    case .saw:
        return 2 * fraction - 1
    }
}

func envelope(time: Double, duration: Double) -> Double {
    let attack = min(0.025, duration * 0.18)
    let release = min(0.10, duration * 0.32)
    let attackLevel = min(1, time / max(attack, 0.001))
    let releaseLevel = min(1, (duration - time) / max(release, 0.001))
    return max(0, min(attackLevel, releaseLevel)) * (1 - 0.16 * time / max(duration, 0.001))
}

func deterministicNoise(index: Int) -> Double {
    let value = sin(Double(index) * 12.9898 + 78.233) * 43_758.5453
    return (value - floor(value)) * 2 - 1
}

func events(for cue: Cue) -> ([ToneEvent], Double, Double) {
    let beat = 60 / cue.tempo
    var events: [ToneEvent] = []

    for (index, note) in cue.melody.enumerated() {
        let start = Double(index) * beat * 0.5
        events.append(ToneEvent(start: start, duration: beat * 0.46, midi: note, waveform: cue.waveform, volume: 0.34))
        events.append(ToneEvent(start: start, duration: beat * 0.42, midi: note - 12, waveform: .triangle, volume: 0.10))
    }

    for (index, note) in cue.bass.enumerated() {
        events.append(ToneEvent(start: Double(index) * beat, duration: beat * 0.88, midi: note, waveform: .triangle, volume: 0.20))
    }

    let chordStart = Double(cue.melody.count) * beat * 0.5
    for (index, note) in cue.finalChord.enumerated() {
        events.append(ToneEvent(start: chordStart, duration: beat * 1.35, midi: note, waveform: index.isMultiple(of: 2) ? .square : .triangle, volume: 0.18))
    }

    return (events, chordStart + beat * 1.55, beat)
}

func render(_ cue: Cue) -> [Int16] {
    let (toneEvents, duration, beat) = events(for: cue)
    let sampleCount = Int(ceil(duration * Double(sampleRate)))
    var samples = [Int16]()
    samples.reserveCapacity(sampleCount)

    for index in 0..<sampleCount {
        let time = Double(index) / Double(sampleRate)
        var mixed = 0.0

        for event in toneEvents where time >= event.start && time < event.start + event.duration {
            let localTime = time - event.start
            let vibrato = 1 + sin(localTime * 2 * Double.pi * 5.2) * 0.003
            let phase = localTime * frequency(for: event.midi) * vibrato
            mixed += oscillator(event.waveform, phase: phase) * envelope(time: localTime, duration: event.duration) * event.volume
        }

        let beatPosition = time.truncatingRemainder(dividingBy: beat)
        if beatPosition < 0.045 {
            let drumEnvelope = 1 - beatPosition / 0.045
            mixed += deterministicNoise(index: index) * drumEnvelope * 0.10
        }
        let halfBeatPosition = time.truncatingRemainder(dividingBy: beat * 0.5)
        if halfBeatPosition < 0.012 {
            mixed += sin(time * 2 * Double.pi * 1_800) * (1 - halfBeatPosition / 0.012) * 0.035
        }

        let endingFade = min(1, (duration - time) / 0.08)
        let softened = tanh(mixed * 1.08) * max(0, endingFade)
        samples.append(Int16(max(-1, min(1, softened)) * Double(Int16.max)))
    }

    return samples
}

func writeWave(samples: [Int16], to url: URL) throws {
    let byteRate = sampleRate * 2
    let dataSize = samples.count * 2
    var data = Data()

    data.append(Data("RIFF".utf8))
    data.appendLittleEndian(UInt32(36 + dataSize))
    data.append(Data("WAVE".utf8))
    data.append(Data("fmt ".utf8))
    data.appendLittleEndian(UInt32(16))
    data.appendLittleEndian(UInt16(1))
    data.appendLittleEndian(UInt16(1))
    data.appendLittleEndian(UInt32(sampleRate))
    data.appendLittleEndian(UInt32(byteRate))
    data.appendLittleEndian(UInt16(2))
    data.appendLittleEndian(UInt16(16))
    data.append(Data("data".utf8))
    data.appendLittleEndian(UInt32(dataSize))
    for sample in samples {
        data.appendLittleEndian(sample)
    }

    try data.write(to: url)
}

for cue in cues {
    let samples = render(cue)
    let url = outputDirectory.appendingPathComponent(cue.filename)
    try writeWave(samples: samples, to: url)
    print("Created \(cue.filename)")
}
