public enum NextEpisodeRule {
    public static func shouldOffer(position: Double, duration: Double, ended: Bool) -> Bool {
        ended || (duration > 600 && position >= duration - 20)
    }
}
