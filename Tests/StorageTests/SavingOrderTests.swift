import Console
import Storage
import Testing

private func cart(kindsOfFirstSoundEffects kinds: [ChannelKind], slots: [Int?]) -> Cart {
    var cart = Cart(name: "Swap", mainLua: "")
    for (number, kind) in kinds.enumerated() {
        cart.soundEffects[number].kind = kind
    }
    cart.musicPatterns[0].soundEffectNumbers = slots
    return cart
}

private func save(_ cart: Cart, over folder: [String: String], writes: Int) -> [String: String] {
    let files = cart.filesInSavingOrder(overSoundEffects: folder["sounds.sfx"])
    return files.prefix(writes).reduce(into: folder) { $0[$1.name] = $1.text }
}

@Test(arguments: 0...3)
func aCutOffSaveAndASecondOneOverItLeaveACartThatOpensWithTheSlotsThatDidNotChange(firstWrites: Int) throws {
    let savedCart = cart(kindsOfFirstSoundEffects: [.pulse, .wave], slots: [0, 5, 1, nil])
    let swappedCart = cart(kindsOfFirstSoundEffects: [.wave, .pulse], slots: [1, 5, 0, nil])
    let laterCart = cart(kindsOfFirstSoundEffects: [.noise, .wave], slots: [nil, 5, 1, 0])
    let folder = save(swappedCart, over: savedCart.files, writes: firstWrites)
    #expect(try Cart(files: folder).musicPatterns[0].soundEffectNumbers[1] == 5)

    for secondWrites in 1...3 {
        let laterFolder = save(laterCart, over: folder, writes: secondWrites)
        #expect(try Cart(files: laterFolder).musicPatterns[0].soundEffectNumbers[1] == 5)
    }
    #expect(save(laterCart, over: folder, writes: .max) == laterCart.files)
}

@Test func savingIntoAFolderWithoutReadableSoundsStartsWithASongThatFitsAnySounds() {
    let cart = cart(kindsOfFirstSoundEffects: [.wave, .pulse], slots: [1, 5, 0, nil])
    for soundsInFolder in [nil, "damaged"] {
        let firstWrite = cart.filesInSavingOrder(overSoundEffects: soundsInFolder)[0]
        #expect(firstWrite.name == "music.song")
        #expect(firstWrite.text == String(repeating: "-- -- -- -- 0\n", count: 64))
    }
}

@Test func theWholeSongIsWrittenRightAfterTheSoundsAndCartJSONLast() {
    let names = threeFileCart().filesInSavingOrder(overSoundEffects: nil).map(\.name)
    #expect(names.prefix(3) == ["music.song", "sounds.sfx", "music.song"])
    #expect(names.last == "cart.json")
}
