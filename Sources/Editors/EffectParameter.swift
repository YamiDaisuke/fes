import Console

private let shortestFadeOutHeard = 2

extension SoundEffect {
    public var effectLengths: ClosedRange<Int> {
        let wholeStep = Int(ticksPerStep)
        return min(shortestFadeOutHeard, wholeStep)...wholeStep
    }
}

extension SoundEffect.Effect {
    public var hasLength: Bool {
        switch self {
        case .slide, .fadeIn, .fadeOut: true
        case .none, .vibrato, .arpeggio: false
        }
    }

    var firstParameter: UInt8 {
        switch self {
        case .vibrato: 0x44
        case .arpeggio: 0x47
        case .none, .slide, .fadeIn, .fadeOut: 0
        }
    }
}

extension SoundEffect.Step {
    public var firstDigit: UInt8 {
        get { parameter >> 4 }
        set { parameter = newValue << 4 | secondDigit }
    }

    public var secondDigit: UInt8 {
        get { parameter & 15 }
        set { parameter = firstDigit << 4 | newValue }
    }

    public func effectLength(in soundEffect: SoundEffect) -> Int {
        Int(parameter == 0 ? soundEffect.ticksPerStep : parameter)
    }

    public mutating func setEffectLength(_ length: Int, in soundEffect: SoundEffect) {
        parameter = length == soundEffect.ticksPerStep ? 0 : UInt8(length)
    }
}
