/// poll-activity D7/D19e: a poll's content as the poll page's state — C-162 when it is empty, C-163 otherwise.
enum PollActivityMapper {
    static func state(_ content: PollContent) -> PollActivityScreen.State {
        PollActivityScreen.State(question: content.question, description: content.description,
                                 choice: content.multiple ? "several" : "one", answers: content.options.map(\.label))
    }
}
