import Console
import Storage

public struct CartMaps: Equatable {
    public var back: Tilemap
    public var front: Tilemap
    public var window: Tilemap

    public init(back: Tilemap, front: Tilemap, window: Tilemap) {
        self.back = back
        self.front = front
        self.window = window
    }
}

extension Cart {
    public var maps: CartMaps {
        get { CartMaps(back: backMap, front: frontMap, window: windowMap) }
        set {
            backMap = newValue.back
            frontMap = newValue.front
            windowMap = newValue.window
        }
    }
}
