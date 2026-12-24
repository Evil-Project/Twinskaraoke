import SDWebImage

nonisolated enum ArtworkImageCache {
    static func diskSize() -> UInt64 {
        UInt64(SDImageCache.shared.totalDiskSize())
    }

    static func prune(completion: (@Sendable () -> Void)? = nil) {
        SDImageCache.shared.deleteOldFiles(completionBlock: completion)
    }

    @MainActor
    static func clear(completion: @escaping @MainActor @Sendable (UInt64) -> Void) {
        SDImageCache.shared.clearMemory()
        SDImageCache.shared.clearDisk { @Sendable in
            let remainingSize = diskSize()
            Task { @MainActor in
                FallbackArtProvider.shared.resetBindings()
                completion(remainingSize)
            }
        }
    }
}
