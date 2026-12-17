import SwiftUI

/// desktop-preview D11, D21: the shell's host for `UI2ShellModel.toast` — d2m's C-141 `SavedToast`, message
/// only, `bottomInset` (the tab bar's height) above the bottom edge on every root, not tappable. The shell owns
/// placement, timing and motion (C-141 deviation 1): a `Task.sleep` started when the toast's id changes and
/// cancelled on the next change — the `UI2ErrorBannerHost` pattern, no `asyncAfter`.
struct UI2ToastHost: View {
    static let duration: Duration = .seconds(2)

    /// The toast after the timer for `expiredId` fires: gone, unless a newer toast has replaced it.
    static func cleared(current: UI2Toast?, expiredId: UUID) -> UI2Toast? {
        current?.id == expiredId ? nil : current
    }

    @Binding var toast: UI2Toast?
    let bottomInset: CGFloat
    @State private var dismissTask: Task<Void, Never>? = nil

    var body: some View {
        VStack {
            Spacer()
            if let toast {
                SavedToast(message: toast.message)
                    .padding(.horizontal, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .id(toast.id)
            }
        }
        .padding(.bottom, bottomInset)
        .allowsHitTesting(false)
        .ignoresSafeArea(.container, edges: .bottom)
        .animation(Motion.standard, value: toast?.id)
        .onChange(of: toast?.id) { _, newId in
            dismissTask?.cancel()
            dismissTask = nil
            guard let newId, let message = toast?.message else { return }
            AccessibilityNotification.Announcement(message).post()
            dismissTask = Task {
                try? await Task.sleep(for: Self.duration)
                guard !Task.isCancelled else { return }
                toast = Self.cleared(current: toast, expiredId: newId)
            }
        }
    }
}
