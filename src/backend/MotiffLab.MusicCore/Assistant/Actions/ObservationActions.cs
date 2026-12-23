using System.Globalization;
using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Observations;

namespace MotiffLab.MusicCore.Assistant.Actions;

/// <summary>
/// «Запомни это» (brief 4.14.9; decision record 0045, section 7): the musician's own words, shown to them on a card as an
/// observation to keep. Nothing is written here: only the musician's «Записать» does that. A card nobody asked for is
/// refused, and so is one with words they did not say (<see cref="MusicianSaid"/>): what the assistant concluded never
/// becomes the musician's observation.
/// </summary>
internal static partial class ObservationActions
{
    /// <summary>The words tidying may add: they tie the musician's words together and say nothing themselves. «Не» and "not" are none of them.</summary>
    private static readonly HashSet<string> s_ties = new(StringComparer.Ordinal)
    {
        "и", "а", "но", "в", "во", "на", "с", "со", "к", "ко", "о", "об", "от", "до", "из", "за", "по", "у", "при", "для", "что", "это", "этот", "эта", "эти", "то", "как", "когда", "если", "так", "же",
        "a", "an", "the", "and", "but", "or", "in", "on", "at", "of", "to", "for", "with", "by", "from", "as", "is", "are", "it", "its", "that", "this", "when", "if", "then", "so",
    };

    internal static IEnumerable<AssistantTool> All()
    {
        yield return new AssistantTool(
            "observation.offer",
            ToolKind.Offer,
            "Shows the musician a card with their own observation about music, for them to correct and write into the list common to all their pieces. Only when they asked to remember or write it down. It writes nothing itself.",
            ToolSchema.Object(("text", ToolSchema.Text(@"^\S[\s\S]{0,999}$"), "The observation in the musician's own words from this question or the one before it, tidied at most: without the request itself, with a capital letter and a full stop. Nothing added, nothing of yours.")),
            static (piece, parameters) =>
            {
                string text = OwnObservations.Clean(parameters.GetProperty("text").GetString()!)!;
                return Refusal(piece.Said.Words, text, piece.Words) is { } refusal
                    ? ToolResult.Refused(refusal)
                    : ToolResult.Acting(new(json => json.WriteString("text", text)));
            });
    }

    /// <summary>Why no card with <paramref name="text"/> is shown for what the musician <paramref name="said"/>; null when they asked for it in these words.</summary>
    private static string? Refusal(string said, string text, Words w)
    {
        if (!Request().IsMatch(said))
        {
            return w.T(
                "The musician did not ask to remember anything. Never offer it: answer the question.",
                "Музыкант не просил ничего запомнить. Не предлагайте этого сами: ответьте на вопрос.");
        }

        IReadOnlySet<int> numbers = SpokenNumbers.In(said);
        return MusicianSaid.Plain(text).Split(' ', StringSplitOptions.RemoveEmptyEntries).FirstOrDefault(word => !IsSaid(word)) is { } unsaid
            ? w.T(
                $"The musician did not say \"{unsaid}\": an observation is their own words. Use only the words they said, or ask in one sentence what to write down.",
                $"Музыкант не говорил «{unsaid}»: наблюдение пишется его словами. Возьмите только слова, которые он сказал, или спросите одной фразой, что записать.")
            : null;

        bool IsSaid(string word) =>
            s_ties.Contains(word.ToLowerInvariant())
            || WordForms.Has(said, word)
            || (int.TryParse(word, NumberStyles.None, CultureInfo.InvariantCulture, out int number) && numbers.Contains(number));
    }

    /// <summary>
    /// The words that ask to keep something, over <see cref="MusicianSaid.Words"/>, which has only spaces between words. Read
    /// broadly: it stops a card where nobody spoke of keeping anything, and the model answers for whether they asked.
    /// </summary>
    [GeneratedRegex(@"\b(?:(?:запомн|запомин|запиш|записа|записыва|сохран|занес|внес|наблюден|заметь|заметк|отмет|пометь|зафиксир|добавь|добавить)\w*|не забы?[тву]\w*|remember|memori[sz]e|observations?|save|jot|(?:do not|don t) forget|(?:my|your|take|make) notes?|(?:make|take|write|keep) a note|note (?:that|this|down)|write (?:this|that|it)|keep this|(?:write|put|get|take)\b.{1,40}?\bdown|keep in mind)\b", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant, AnswerMarkup.PatternLimit)]
    private static partial Regex Request();
}