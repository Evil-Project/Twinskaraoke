/// Features that are turned on or off by hand for a release.
nonisolated enum FeatureSwitches {
    /// The yearly Karaoke Recap. `false` hides the Home card, the avatar dot and
    /// the Account row for everyone, and stops asking the server for a recap.
    static let isRecapActive = true
}
