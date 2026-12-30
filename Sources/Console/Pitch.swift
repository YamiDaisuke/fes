private let highestNote: UInt8 = 95

// C8 to B8 in 1/65,536 Hz, equal temperament with A4 = 440 Hz; each octave down halves them.
private let topOctave: [UInt32] = [
    274_334_289, 290_647_054, 307_929_828, 326_240_288, 345_639_545, 366_192_342,
    387_967_272, 411_037_006, 435_478_539, 461_373_440, 488_808_132, 517_874_176,
]

func frequencyIn65536thsOfHz(note: UInt8) -> UInt32 {
    let note = Int(min(note, highestNote))
    let octavesBelowTop = 7 - note / 12
    return topOctave[note % 12] >> octavesBelowTop
}
