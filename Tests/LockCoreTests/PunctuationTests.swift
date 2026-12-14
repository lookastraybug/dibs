import LockCore
import Testing

@Test(arguments: [
    ("if i call daniel will he come", "If I call Daniel, will he come?", "If I call Daniel, will he come?"),
    // Different words stay mine.
    ("this is the take two that is great", "This is the take too. That's great.", "This is the take two. That is great."),
    // Someone else's words in between bring neither their words nor their full stop.
    ("close the open window check whether", "Close the open window. Our museum trip begins early and check whether", "Close the open window check whether."),
    ("i think i'm done", "", "I think I'm done."),
    ("the log is on github", "The log is on GitHub", "The log is on GitHub."),
    // A capital that only starts a sentence does not carry over.
    ("so the log is long", "So. The log is long.", "So. The log is long."),
    ("and the log is long", "The log is long.", "And the log is long."),
    ("", "Hello.", ""),
])
func marksAreCopiedButWordsNever(text: String, model: String, expected: String) {
    let result = punctuate(text, like: model)
    #expect(result == expected)
    #expect(words(in: result) == words(in: text))
}
