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
/// still call a tool instead, or say that the question is off the subject. What was shown before a tool is checked against
/// what the app had told by then, so nothing the tool told changes it, and this turn's text stands below it. It comes back
/// as markup, so what would not read back the same (a paragraph that is only «Из нот») waits for the whole answer.
/// </summary>
public sealed class AnswerAsWritten
{
    /// <summary>What ends a line, as <see cref="string.ReplaceLineEndings()"/> has it.</summary>
    private static readonly SearchValues<char> s_lineEnds = SearchValues.Create("\r\n\f\u0085\u2028\u2029");

    private readonly AnswerGround _ground;
    private readonly AssistantAnswer? _before;
    private readonly StringBuilder _text = new();
    private CheckedAnswer? _shown;

    /// <param name="question">The question and what followed it (<see cref="TurnRequest.InQuestion"/>).</param>
    public AnswerAsWritten(JsonElement context, IReadOnlyList<TurnEntry> question, Words words)
    {
        ArgumentNullException.ThrowIfNull(question);
        var results = new List<ToolOutcome>();
        foreach (TurnEntry entry in question)
        {
            if (entry is { Kind: TurnEntryKind.ToolCalls, Text: { } shown })
            {
                var ground = AnswerGround.Of(context, results, words);
                _before = ReadBack(shown, ground, _before);
            }

            results.AddRange(entry.Results);
        }

        _ground = AnswerGround.Of(context, results, words);
    }

    /// <summary>What this turn gave to be shown, as markup, without what was shown before its tools; null when nothing.</summary>
    public string? Shown => _shown is null ? null : Added(_shown.Answer);

    /// <summary>Takes the next piece of the text; gives all that is ready when there is more of it than the last time, else null.</summary>
    public CheckedAnswer? Add(string piece)
    {
        ArgumentNullException.ThrowIfNull(piece);
        _text.Append(piece);
        if (!piece.AsSpan().ContainsAny(s_lineEnds))
        {
            return null;
        }

        AnswerMarkup markup = Settled();
        if (!markup.GoesOn || Checked(markup) is not { } ready || Size(ready.Answer) <= Size(_shown?.Answer ?? _before)
            || Json(ReadBack(Added(ready.Answer), _ground, _before)) != Json(ready.Answer))
        {
            return null;
        }

        _shown = ready;
        return ready;
    }

    /// <summary>The whole answer, once the model has written it; null when it says nothing.</summary>
    public CheckedAnswer? Whole() => Checked(AnswerMarkup.Read(_text.ToString(), _ground.Says));

    /// <summary>What stands of an answer that broke off: everything that had ended, and nothing half written; null when nothing had.</summary>
    public CheckedAnswer? BrokenOff() => Checked(Settled());

    /// <summary>What stood before a tool, from the markup it was sent back as (<see cref="Shown"/>).</summary>
    private static AssistantAnswer? ReadBack(string shown, AnswerGround ground, AssistantAnswer? before) =>
        AnswerCheck.Check(AnswerMarkup.Read(shown, ground.Says, goesOn: true), ground, before)?.Answer;

    /// <summary>What <paramref name="answer"/> holds beyond what was shown before this turn, as markup.</summary>
    private string Added(AssistantAnswer answer) =>
        AnswerMarkupWriter.Write(_before is null ? answer : new AssistantAnswer { Parts = [.. answer.Parts.Skip(_before.Parts.Count)] }, goesOn: true);

    private static string Json(AssistantAnswer? answer)
    {
        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer))
        {
            (answer ?? new AssistantAnswer()).Write(json);
        }

        return Encoding.UTF8.GetString(buffer.ToArray());
    }

    private AnswerMarkup Settled() => AnswerMarkup.ReadSettled(_text.ToString(), _ground.Says);

    private CheckedAnswer? Checked(AnswerMarkup markup) => AnswerCheck.Check(markup, _ground, _before);

    private static int Size(AssistantAnswer? answer) =>
        answer is null ? 0 : (answer.Lead.Count > 0 ? 1 : 0) + answer.More.Count + answer.Parts.Count;
}