import SwiftUI

/// invite-member D10: the send and its error routing, apart from the view so it is testable.
enum InviteMemberSend {
    static let fallbackMessage = "Couldn't send the invite"
    /// Owner 2026-11-29: SMS isn't supported yet. The server answers a send that failed at its SMS
    /// step with this message (and `code: SMS_UNAVAILABLE`); the screen shows its
    /// `sms-unavailable` result instead of an error banner.
    static let smsUnavailableMessage = "SMS invite unavailable"

    enum Outcome: Equatable { case sent, smsUnavailable, failed }

    @MainActor
    static func run(groupId: String, name: String, phone: String,
                    actions: InviteActions = InviteActions(), state: AppState? = nil) async -> Bool {
        await outcome(groupId: groupId, name: name, phone: phone, actions: actions, state: state) == .sent
    }

    @MainActor
    static func outcome(groupId: String, name: String, phone: String,
                        actions: InviteActions = InviteActions(), state: AppState? = nil) async -> Outcome {
        let state = state ?? AppState.shared
        let generation = state.initialLoad.generation
        guard !Task.isCancelled else { return .failed }
        do {
            _ = try await actions.sendInvite(groupId: groupId, recipientPhone: phone, recipientName: name)
            return state.initialLoad.isCurrent(generation) && !Task.isCancelled ? .sent : .failed
        } catch {
            // Silent: the old send no longer belongs to this session or visible operation.
            guard state.initialLoad.isCurrent(generation), !Task.isCancelled, !GroupActions.isCancellation(error) else { return .failed }
            let serverMessage: String? = { if case APIError.serverError(let m) = error { return m } else { return nil } }()
            // Not an error to surface: the screen's sms-unavailable result says it.
            if serverMessage == smsUnavailableMessage { return .smsUnavailable }
            state.recordError(error, context: "InviteMemberContainer.send", surface: true,
                              friendlyMessage: serverMessage ?? fallbackMessage)
            return .failed
        }
    }
}

/// invite-member D1: hosts the d2m-built `InviteMemberScreen` for one group. Owns the send's
/// in-flight flag and moves the screen to `sent` after a successful send (D7b); View invite is
/// hidden (D4, D7a). Exits per D11: Cancel / Done / step-3 back pop the whole flow to
/// `returnDepth`; step-1 back pops one page.
struct InviteMemberContainer: View {
    let groupId: String
    let returnDepth: Int

    @Environment(\.ui2Navigator) private var navigator
    @State private var step = "name"
    @State private var sentName = ""
    @State private var sentDigits = ""
    @State private var sending = false
    @State private var sendOperation: UUID?

    var body: some View {
        InviteMemberScreen(
            state: .init(step: step, inviteeName: sentName, digits: sentDigits, sending: sending),
            showsViewInvite: false,
            onBack: { navigator.pop() },
            onCancel: { navigator.popTo(returnDepth) },
            onSendInvite: { name, phone in send(name: name, phone: phone) },
            onDone: { navigator.popTo(returnDepth) }
        )
        .ui2PushedPageFill()
    }

    private func send(name: String, phone: String) {
        guard !sending else { return }                          // §3 sending: one request in flight
        sending = true
        let generation = AppState.shared.initialLoad.generation
        let operation = UUID()
        sendOperation = operation
        Task { @MainActor in
            guard AppState.shared.initialLoad.isCurrent(generation), sendOperation == operation, !Task.isCancelled else { return }
            let outcome = await InviteMemberSend.outcome(groupId: groupId, name: name, phone: phone)
            guard AppState.shared.initialLoad.isCurrent(generation), sendOperation == operation else { return }
            sendOperation = nil
            sending = false
            guard !Task.isCancelled else { return }
            switch outcome {
            case .sent:
                sentName = name
                sentDigits = String(phone.dropFirst(2))          // "+1" + 10 digits → the 10 digits
                step = "sent"
            case .smsUnavailable:
                step = "sms-unavailable"                         // owner 2026-11-29: SMS not supported yet
            case .failed:
                break
            }
        }
    }
}
