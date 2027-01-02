import Console
import Editors
import Storage
import Testing

@Test func changingKindHoldsTonesToTheNewKindsHighestAndKeepsNotesVolumesAndEffects() {
    var sound = SoundEffect()
    sound.kind = .wave
    sound.steps[0] = SoundEffect.Step(note: 40, tone: 6, volume: 9, effect: .slide, parameter: 3)
    sound.steps[1] = SoundEffect.Step(note: 41, tone: 2, volume: 0)
    var expected = sound
    expected.kind = .pulse
    expected.steps[0].tone = 3

    sound.changeKind(to: .pulse)

    #expect(sound == expected)
}

@Test func everyKindChangeTheEditorAllowsGivesACartThatOpensAlsoWhenOnlyTheSoundEffectsWereSaved() throws {
    var savedCart = Cart(name: "Kinds", mainLua: "")
    for number in savedCart.soundEffects.indices {
        let kind = ChannelKind.allCases[number % 3]
        savedCart.soundEffects[number].kind = kind
        savedCart.soundEffects[number].steps[31].tone = kind.highestTone
    }
    savedCart.musicPatterns[0].soundEffectNumbers = [0, 3, 1, 2]
    savedCart.musicPatterns[63].soundEffectNumbers = [nil, 60, nil, 62]
    #expect(savedCart.firstPattern(playing: 62) == 63)
    #expect(savedCart.firstPattern(playing: 4) == nil)

    for kind in ChannelKind.allCases {
        var editedCart = savedCart
        for number in savedCart.soundEffects.indices where savedCart.firstPattern(playing: number) == nil {
            editedCart.soundEffects[number].changeKind(to: kind)
        }
        #expect(try Cart(files: editedCart.files) == editedCart)

        var cutOffFiles = savedCart.files
        cutOffFiles["sounds.sfx"] = editedCart.files["sounds.sfx"]
        #expect(throws: Never.self) { try Cart(files: cutOffFiles) }
    }
}

@Test(arguments: [(1, 1), (33, 32), (37, 36), (70, 72), (255, 255)] as [(speed: UInt8, shown: UInt8)])
func theSpeedFaderStandsOnTheStopNearestToTheSpeed(speed: UInt8, shown: UInt8) {
    #expect(speedStops[speedStop(nearest: speed)] == shown)
}
