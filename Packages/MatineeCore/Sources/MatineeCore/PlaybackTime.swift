public enum PlaybackTime {
    public static func elapsedSeconds(milliseconds: Int64) -> Int {
        Int(max(0, milliseconds) / 1_000)
    }
}
