using System.Buffers;
using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.MusicCore.Assistant.Answers;

/// <summary>
/// An answer while the model writes it (decision record 0045, section 6; docs/assistant-answer.md, "As it is written"):
/// it takes the text piece by piece, cut anywhere, and gives what is ready to be shown, checked by <see cref="AnswerCheck"/>.
/// What it gave once stays in everything it gives later, word for word and mark for mark, up to the whole answer; what a
/// later word could still change is held back. Nothing is ready before a first heading stands: until then the model may
/// still call a tool instead, or say that the question is off the subject.
/// </summary>
/// <param name="results">The results of the tools run for this question.</param>
/// <param name="before">What the model told the musician for this question before it called a tool, which this text goes on from; null when nothing.</param>
public sealed class AnswerAsWritten(JsonElement context, IReadOnlyList<ToolOutcome> results, Words words, string? before = null)
{
    /// <summary>What ends a line, as <see cref="string.ReplaceLineEndings()"/> has it.</summary>
    private static readonly SearchValues<char> s_lineEnds = SearchValues.Create("\r\n\f\u0085\u2028\u2029");

    private readonly AnswerGround _ground = AnswerGround.Of(context, results, words);
    private readonly StringBuilder _text = new(before is null ? "" : $"{before}\n\n");
    private int _shown;

    /// <summary>Whether something of the answer was given to be shown, in this turn or before its tools.</summary>
    public bool IsShown => _shown > 0 || before is not null;

    /// <summary>Takes the next piece of the text; gives all that is ready when there is more of it than the last time, else null.</summary>
    public CheckedAnswer? Add(string piece)
    {
        ArgumentNullException.ThrowIfNull(piece);
        _text.Append(piece);
        if (!piece.AsSpan().ContainsAny(s_lineEnds))
        {
            return null;
        }

        AnswerMarkup markup = AnswerMarkup.ReadSettled(_text.ToString());
        if (markup.Parts.Count == 0 && !AnswerCheck.GoesOn(markup, _ground))
        {
            return null;
        }

        CheckedAnswer? ready = AnswerCheck.Check(markup, _ground);
        int size = ready is null ? 0 : Size(ready.Answer);
        if (size <= _shown)
        {
            return null;
        }

        _shown = size;
        return ready;
    }

    /// <summary>The whole answer, once the model has written it; null when it says nothing.</summary>
    public CheckedAnswer? Whole() => AnswerCheck.Check(AnswerMarkup.Read(_text.ToString()), _ground);

    /// <summary>What stands of an answer that broke off: everything that had ended, and nothing half written; null when nothing had.</summary>
    public CheckedAnswer? BrokenOff() => AnswerCheck.Check(AnswerMarkup.ReadSettled(_text.ToString()), _ground);

    private static int Size(AssistantAnswer answer) => (answer.Lead.Count > 0 ? 1 : 0) + answer.More.Count + answer.Parts.Count;
}
