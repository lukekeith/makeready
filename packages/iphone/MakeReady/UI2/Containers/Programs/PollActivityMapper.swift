/// poll-activity D7/D19e: a poll's content as the poll page's state — C-162 when it is empty, C-163 otherwise.
enum PollActivityMapper {
    /// `ground` and `style` are the page's stored ground and `style` (D44); nil draws today's page.
    static func state(_ content: PollContent, ground: String? = nil, style: ActivityPageStyle? = nil) -> PollActivityScreen.State {
        PollActivityScreen.State(question: content.question, description: content.description,
                                 choice: content.multiple ? "several" : "one", answers: content.options.map(\.label),
                                 ground: ground, style: style)
    }
}
