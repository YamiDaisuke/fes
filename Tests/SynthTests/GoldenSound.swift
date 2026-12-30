import Foundation
import Testing

func expectSamplesMatchGolden(
    _ samples: [Float],
    named name: String,
    filePath: StaticString = #filePath,
    sourceLocation: SourceLocation = #_sourceLocation
) throws {
    let goldenDirectory = URL(fileURLWithPath: "\(filePath)").deletingLastPathComponent().appendingPathComponent("Golden")
    let goldenURL = goldenDirectory.appendingPathComponent("\(name).wav")
    let actualURL = goldenDirectory.appendingPathComponent("\(name).actual.wav")
    let wav = Data(wavData(samples))

    if ProcessInfo.processInfo.environment["FES_RECORD_GOLDENS"] == "1" {
        try wav.write(to: goldenURL)
        Issue.record("Recorded \(goldenURL.path), run again without FES_RECORD_GOLDENS", sourceLocation: sourceLocation)
        return
    }

    guard let golden = FileManager.default.contents(atPath: goldenURL.path) else {
        try wav.write(to: actualURL)
        Issue.record(
            """
            Golden \(goldenURL.path) is missing.
            Actual sound written to \(actualURL.path).
            Record it with FES_RECORD_GOLDENS=1 swift test.
            """,
            sourceLocation: sourceLocation
        )
        return
    }

    if golden == wav {
        try? FileManager.default.removeItem(at: actualURL)
        return
    }

    try wav.write(to: actualURL)
    Issue.record(
        """
        Sound does not match golden \(goldenURL.path).
        Actual sound written to \(actualURL.path).
        If the change is intended, re-record with FES_RECORD_GOLDENS=1 swift test.
        """,
        sourceLocation: sourceLocation
    )
}

// WAV layout: http://soundfile.sapp.org/doc/WaveFormat/ (PCM, 1 channel, 48,000 Hz, 16 bits).
private func wavData(_ samples: [Float]) -> [UInt8] {
    let sampleRate: UInt32 = 48_000
    let bytesPerSample: UInt16 = 2
    let dataLength = UInt32(samples.count) * UInt32(bytesPerSample)
    var wav: [UInt8] = Array("RIFF".utf8) + littleEndian(36 + dataLength) + Array("WAVE".utf8)
    let pcm: UInt16 = 1
    let channels: UInt16 = 1
    wav += Array("fmt ".utf8) + littleEndian(UInt32(16)) + littleEndian(pcm) + littleEndian(channels)
    wav += littleEndian(sampleRate) + littleEndian(sampleRate * UInt32(bytesPerSample))
    wav += littleEndian(bytesPerSample) + littleEndian(bytesPerSample * 8)
    wav += Array("data".utf8) + littleEndian(dataLength)
    for sample in samples {
        wav += littleEndian(UInt16(bitPattern: Int16(sample * 32_768)))
    }
    return wav
}

private func littleEndian<Integer: FixedWidthInteger>(_ value: Integer) -> [UInt8] {
    withUnsafeBytes(of: value.littleEndian, Array.init)
}
