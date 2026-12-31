private let longestShownReason = 200

public struct CartFileError: Error, CustomStringConvertible {
    public var file: String
    public var line: Int?
    public var reason: String

    public var description: String {
        let scalars = reason.unicodeScalars
        let shownReason = scalars.count > longestShownReason ? String(scalars.prefix(longestShownReason)) + "…" : reason
        return if let line {
            "\(file) line \(line): \(shownReason)"
        } else {
            "\(file): \(shownReason)"
        }
    }
}
