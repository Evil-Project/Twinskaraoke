import SwiftUI

/// Home and New share their pull-to-refresh action with this button so saved
/// shelves can also be refreshed with a tap, a keyboard, or VoiceOver.
struct HomeSavedContentNotice: View {
    let refresh: () async -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isRefreshing = false

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AM.Spacing.m) {
                status
                Spacer(minLength: 0)
                action
            }
            VStack(alignment: .leading, spacing: AM.Spacing.s) {
                status
                action
            }
        }
        .padding(AM.Spacing.m)
        .frame(maxWidth: AM.Layout.wideContentMaxWidth, alignment: .leading)
        .background(Color.appSecondaryBackground, in: .rect(cornerRadius: AM.Radius.card))
        .padding(.horizontal, AM.Spacing.screenMargin)
        .frame(maxWidth: .infinity)
    }

    private var status: some View {
        Label {
            VStack(alignment: .leading, spacing: AM.Spacing.xs) {
                Text("Couldn't Refresh")
                    .font(AM.Font.rowTitle)
                    .bold()
                Text(.homeSavedContent)
                    .font(AM.Font.rowSubtitle)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        } icon: {
            if !dynamicTypeSize.isAccessibilitySize {
                Image(systemName: "exclamationmark.icloud")
                    .foregroundStyle(Color.appAccent)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.savedContentNotice")
    }

    private var action: some View {
        Button(action: retry) {
            if isRefreshing {
                ProgressView("Refreshing…")
            } else if dynamicTypeSize.isAccessibilitySize {
                Text("Try Again")
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Label("Try Again", systemImage: "arrow.clockwise")
            }
        }
        .controlSize(.large)
        .buttonStyle(.bordered)
        .tint(Color.appAccent)
        .foregroundStyle(.primary)
        .disabled(isRefreshing)
        .accessibilityIdentifier("home.retryRefresh")
    }

    private func retry() {
        guard !isRefreshing else { return }
        AppHaptic.selection.play()
        isRefreshing = true
        Task {
            defer { isRefreshing = false }
            await refresh()
        }
    }
}

#Preview {
    HomeSavedContentNotice {}
        .dynamicTypeSize(.accessibility5)
}
