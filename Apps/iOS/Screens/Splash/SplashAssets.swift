import SwiftUI

nonisolated struct SplashBundledAsset: Codable, Identifiable {
    let id: String
    let title: String
    let category: String
    let filename: String
    let description: String
}
enum SplashBundledAssets {
    /// Finds a bundled resource in either flattened or preserved splash resource folders.
    static func url(_ name: String, bundle: Bundle = .main) -> URL? {
        let path = name as NSString
        let basename = path.deletingPathExtension
        let ext = path.pathExtension
        return bundle.url(forResource: basename, withExtension: ext)
            ?? bundle.url(forResource: basename, withExtension: ext, subdirectory: "SplashScreens/Assets")
            ?? bundle.url(forResource: basename, withExtension: ext, subdirectory: "Resources/SplashScreens/Assets")
            ?? bundle.url(forResource: basename, withExtension: ext, subdirectory: "SplashScreens")
            ?? bundle.url(forResource: basename, withExtension: ext, subdirectory: "Resources/SplashScreens")
    }
    /// Decodes the bundled gallery catalog used by foreground and background image pickers.
    static func catalog(bundle: Bundle = .main) throws -> [SplashBundledAsset] {
        guard let url = url("splash-assets.json", bundle: bundle) else { throw SplashError(message: "Bundled asset catalog is missing.") }
        return try JSONDecoder().decode([SplashBundledAsset].self, from: Data(contentsOf: url))
    }
    /// Loads and validates a gallery image before embedding it in the walkthrough JSON.
    static func data(_ asset: SplashBundledAsset, bundle: Bundle = .main) throws -> Data {
        guard let url = url(asset.filename, bundle: bundle) else { throw SplashError(message: "Missing bundled asset: \(asset.title).") }
        let data = try Data(contentsOf: url)
        try SplashContent.validateImage(data, description: asset.description, prefix: "\(asset.title): ")
        return data
    }
    /// Loads the proposed install draft without replacing the active bundled install content.
    static func proposedInstall(bundle: Bundle = .main) throws -> SplashContent {
        guard let url = url("install-proposed.json", bundle: bundle) else { throw SplashError(message: "Proposed install walkthrough is missing.") }
        return try SplashContent.decode(Data(contentsOf: url), expectedKind: .install)
    }
}
struct SplashAssetGallery: View {
    let selected: (SplashBundledAsset, Data) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var assets: [SplashBundledAsset] = []
    @State private var message: String?
    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(Set(assets.map(\.category))).sorted(), id: \.self) { category in
                    Section(category) {
                        ForEach(assets.filter { $0.category == category }) { asset in
                            Button {
                                do { selected(asset, try SplashBundledAssets.data(asset)); dismiss() }
                                catch { message = error.localizedDescription }
                            } label: {
                                HStack {
                                    if let data = try? SplashBundledAssets.data(asset), let image = UIImage(data: data) {
                                        Image(uiImage: image).resizable().scaledToFit().frame(width: 64, height: 64)
                                            .accessibilityHidden(true)
                                    }
                                    Text(asset.title).foregroundStyle(.primary)
                                }
                            }.accessibilityIdentifier("SplashAsset.\(asset.id)")
                        }
                    }
                }
            }
            .navigationTitle("Bundled Assets")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .splashNotice($message)
            .task { do { assets = try SplashBundledAssets.catalog() } catch { message = error.localizedDescription } }
        }
    }
}
