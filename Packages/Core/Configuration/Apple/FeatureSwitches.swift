/// Features that are turned on or off by hand for a release.
nonisolated enum FeatureSwitches {
    /// The yearly Karaoke Recap, the listener's own and the website's. `false`
    /// hides the Home card, the avatar dot and the Account rows for everyone, and
    /// stops asking the servers for either recap.
    static let isRecapActive = true
}
