import SwiftUI

/// Apple Music's Library edit checkmark: a filled accent circle while a
/// category is shown, an empty one while it's hidden, and the whole row taps.
///
/// A `Toggle`, not the list's own selection circles. The list's multi-select
/// lifts every selected row with the one being dragged, so with most
/// categories shown, a drag to reorder one picked up all of them.
struct LibraryCategoryToggleStyle: ToggleStyle {
    @ScaledMetric(relativeTo: .title2) private var circleWidth: CGFloat = 28

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: AM.Spacing.m) {
                Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(configuration.isOn ? Color.appAccent : Color.secondary)
                    .frame(width: circleWidth)
                    .accessibilityHidden(true)
                configuration.label
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
