public struct WaveShape: Equatable, Sendable {
    public var heights: [UInt8]

    public init(heights: [UInt8]) {
        self.heights = heights
    }

    public static let defaults = [triangle, saw, square, sine, softSaw, organ, reed, buzz]

    private static let triangle = WaveShape(heights: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0])
    private static let saw = WaveShape(heights: [0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14, 15, 15])
    private static let square = WaveShape(heights: [15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 15, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
    private static let sine = WaveShape(heights: [8, 10, 11, 12, 13, 14, 15, 15, 15, 15, 14, 13, 12, 11, 10, 8, 7, 5, 4, 3, 2, 1, 0, 0, 0, 0, 1, 2, 3, 4, 5, 7])
    private static let softSaw = WaveShape(heights: [9, 13, 15, 15, 14, 13, 11, 11, 11, 11, 11, 10, 9, 8, 8, 8, 7, 7, 7, 6, 5, 4, 4, 4, 4, 4, 2, 1, 0, 0, 2, 6])
    private static let organ = WaveShape(heights: [10, 13, 15, 15, 14, 12, 12, 12, 13, 13, 11, 9, 6, 5, 5, 6, 9, 10, 10, 9, 6, 4, 2, 2, 3, 3, 3, 1, 0, 0, 2, 5])
    private static let reed = WaveShape(heights: [11, 15, 14, 11, 10, 11, 11, 10, 10, 11, 11, 10, 11, 14, 15, 11, 4, 0, 1, 4, 5, 4, 4, 5, 5, 4, 4, 5, 4, 1, 0, 4])
    private static let buzz = WaveShape(heights: [12, 15, 11, 8, 8, 10, 8, 7, 8, 9, 8, 7, 8, 8, 7, 7, 8, 8, 7, 7, 8, 7, 6, 7, 8, 7, 5, 7, 7, 4, 0, 3])
}
