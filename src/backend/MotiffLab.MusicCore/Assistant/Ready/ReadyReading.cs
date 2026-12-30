using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Ready;

/// <summary>What every ready answer is made from and of: the piece's map, its melody, and the bars as an answer writes them.</summary>
internal sealed class ReadyReading(AssistantPiece piece)
{
    /// <summary>The most places an answer shows; it says when there are more.</summary>
    public const int MostPlaces = 9;

    private readonly BarText _shown = BarText.OnScreen(piece.Words, piece.Meter);

    public AssistantPiece Piece { get; } = piece;

    public Words Words { get; } = piece.Words;

    public PieceDna Map { get; } = piece.Map();

    public Note[] Melody { get; } = MusicalIdeas.MelodyLine(piece.Notes);

    /// <summary>The bars as a place of an answer, a pickup with the beat it starts in.</summary>
    public AnswerPlace Bars(int from, int to) => from == 0 && _shown.Pickup is { } pickup
        ? new AnswerPlace(from, to) { FromBeat = pickup.Beat, FromPart = pickup.Part?.Sign }
        : new AnswerPlace(from, to);

    /// <summary>«5–8» as a place that can be opened, where an answer writes it in a line or a table.</summary>
    public AnswerInline Link(int from, int to) => new(_shown.Run(from, to)) { Bars = Bars(from, to) };

    /// <summary>«в 4.», «в 5–8»: the bars inside a sentence.</summary>
    public string In(int from, int to) => _shown.In([.. Enumerable.Range(from, to - from + 1)], 1);

    /// <summary>«8., 10–11 и ещё 2»: bars as a list of their own.</summary>
    public string Listed(IReadOnlyList<int> bars) => _shown.Bars(bars, 4);

    /// <summary>«5–7», «8.»: a place inside a list.</summary>
    public string Run(AnswerPlace place) => _shown.Run(place.From, place.To);

    /// <summary>«Похоже, …»: what the app worked out from the notes.</summary>
    public string Likely(string claim) => Words.T($"It seems {claim}", $"Похоже, {claim}");

    /// <summary>«ещё раз», «ещё 3 раза»; "once more", "3 more times": how often something is heard beside where it was asked about.</summary>
    public string More(int count) => (Words.IsRussian, count) switch
    {
        (true, 1) => "ещё раз",
        (true, _) => $"ещё {Words.Times(count)}",
        (_, 1) => "once more",
        (_, 2) => "twice more",
        _ => $"{count} more times",
    };

    /// <summary>«Часть нот ещё не проверена…» where <paramref name="noteIds"/> hold recognised notes still to check; null where none does.</summary>
    public string? Doubt(IEnumerable<string> noteIds) => Piece.Doubt.BarsOf(noteIds) is { Count: > 0 } bars
        ? BarText.Ended(Words.T($"Some of the notes here are still to check: {Listed(bars)}", $"Часть нот здесь ещё нужно проверить: {Listed(bars)}"))
        : null;

    /// <summary>
    /// An answer: its point, the paragraphs and blocks under it (nulls left out), what it offers; from the notes, as each is.
    /// </summary>
    public static AssistantAnswer Answer(string lead, IEnumerable<object?> more, params IEnumerable<AnswerAction?> actions) => new()
    {
        Lead = [new AnswerInline(lead)],
        More = [.. more.OfType<object>().Select(static block => block as AnswerBlock ?? new AnswerText([new AnswerInline((string)block)]))],
        Sources = [AnswerSource.Notes],
        Actions = [.. actions.OfType<AnswerAction>()],
    };

    /// <summary>«Послушать все места подряд» of two places or more, «Послушать 16–23» of one.</summary>
    public AnswerAction? Hear(IReadOnlyList<AnswerPlace> places) => places switch
    {
        [] => null,
        [var only] => Hear(only),
        _ => new AnswerAction(AnswerActionKind.PlayAll, Words.T("Listen to all the places in a row", "Послушать все места подряд"), null) { Places = places },
    };

    public AnswerAction Hear(AnswerPlace place) =>
        new(AnswerActionKind.Play, Words.T($"Listen to {Run(place)}", $"Послушать {Run(place)}"), place);

    /// <summary>«Здесь первые 9.» where there are more places than an answer shows.</summary>
    public string? Cut(int places) => places > MostPlaces ? Words.T($"The first {MostPlaces} here.", $"Здесь первые {MostPlaces}.") : null;
}