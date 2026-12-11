public struct ChannelRegisters: Equatable {
    public var frequencyIn65536thsOfHz: UInt32
    public var volume: UInt8
    public var tone: UInt8

    public init(frequencyIn65536thsOfHz: UInt32 = 0, volume: UInt8 = 0, tone: UInt8 = 0) {
        self.frequencyIn65536thsOfHz = frequencyIn65536thsOfHz
        self.volume = volume
        self.tone = tone
    }

    var clampedVolume: Int32 { Int32(min(volume, 15)) }
}

public struct APURegisters: Equatable {
    public static let byteCount = 56
    static let channelCount = 4
    static let bytesPerChannel = 6
    static let waveTableLength = 32
    static let waveTableOffset = channelCount * bytesPerChannel

    public var channels = [ChannelRegisters](repeating: ChannelRegisters(), count: channelCount)
    public var waveTable = [UInt8](repeating: 0, count: waveTableLength)

    public init() {}

    public init?(bytes: [UInt8]) {
        guard bytes.count == Self.byteCount else { return nil }
        for channel in 0..<Self.channelCount {
            let start = channel * Self.bytesPerChannel
            channels[channel] = ChannelRegisters(
                frequencyIn65536thsOfHz: UInt32(bytes[start]) | UInt32(bytes[start + 1]) << 8
                    | UInt32(bytes[start + 2]) << 16 | UInt32(bytes[start + 3]) << 24,
                volume: bytes[start + 4],
                tone: bytes[start + 5]
            )
        }
        waveTable = Array(bytes[Self.waveTableOffset...])
    }

    public var bytes: [UInt8] {
        var bytes: [UInt8] = []
        for channel in channels {
            let frequency = channel.frequencyIn65536thsOfHz
            bytes += [UInt8(truncatingIfNeeded: frequency), UInt8(truncatingIfNeeded: frequency >> 8),
                      UInt8(truncatingIfNeeded: frequency >> 16), UInt8(truncatingIfNeeded: frequency >> 24)]
            bytes += [channel.volume, channel.tone]
        }
        return bytes + waveTable
    }
}
