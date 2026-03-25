import SwiftUI

private let goldenBrown = Color(red: 0.72, green: 0.53, blue: 0.15)

struct SyncIndicatorView: View {
    let state: SyncIndicatorState

    var body: some View {
        Group {
            if state.isVisible {
                indicator
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: state.isVisible)
        .animation(.easeInOut(duration: 0.4), value: state.displayMode == .failed)
    }

    @ViewBuilder
    private var indicator: some View {
        switch state.displayMode {
        case .syncing:
            ProgressView()
                .controlSize(.regular)
                .tint(goldenBrown)
                .scaleEffect(1.5)
        case .failed:
            Image(systemName: "exclamationmark.icloud")
                .font(.footnote)
                .foregroundStyle(.red.opacity(0.8))
        case .hidden:
            EmptyView()
        }
    }
}
