using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Pieces;

/// <summary>
/// A bookmark (0018, section 5): a titled stretch of the piece in a category, the player's own entry in
/// the Contents of the piece. Bookmarks replace the Tag mark of 0013.
/// </summary>
/// <remarks>
/// A bookmark is kept as its span, so it stays put when the layout changes or a phrase goes; only a phrase's boundary the
/// musician moves takes the bookmarks of the phrases beside it along (<c>PhraseBookmarks.WithPhrases</c>, assignment of 29 December
/// 2026). The order of a project's bookmarks is the player's order; the score order is by span.
/// </remarks>
/// <param name="Title">The title, trimmed and never blank: the bar range (<see cref="BarsTitle"/>) for one the musician gave no name (<see cref="IsNamed"/>).</param>
public sealed record Bookmark(string Id, string Title, string CategoryId, TickSpan Span, bool FromPhrase, DateTimeOffset CreatedAt)
{
    private static readonly Words[] s_languages = [Words.English, Words.Russian];

    public string Id { get; } = !string.IsNullOrWhiteSpace(Id) ? Id : throw new ArgumentException("A bookmark needs an id.", nameof(Id));

    public string Title { get; init; } = !string.IsNullOrWhiteSpace(Title) ? Title.Trim() : throw new ArgumentException("A bookmark needs a title.", nameof(Title));

    public string CategoryId { get; init; } = !string.IsNullOrWhiteSpace(CategoryId) ? CategoryId : throw new ArgumentException("A bookmark needs a category.", nameof(CategoryId));

    /// <summary>
    /// "bars 1–8" / "такты 1–8": the bars of <paramref name="span"/> in <paramref name="meter"/>, the title a bookmark starts
    /// with and the name of an idea kept with a note alone; the one owner of this text (marks, and the bookmarks following
    /// other working notes).
    /// </summary>
    internal static string BarsTitle(MeterMap meter, TickSpan span, Words words) =>
        words.Bars(meter.BarAt(span.Onset).Number, meter.BarAt(new Tick(span.End.Value - 1)).Number);

    /// <summary>Whether its title is a name, not only the bars title of its place, in either language: an app shows an unnamed one by its bars alone.</summary>
    internal bool IsNamed(MeterMap meter) => !s_languages.Any(words => Title == BarsTitle(meter, Span, words));

    /// <summary>
    /// The bookmark over <paramref name="span"/> in <paramref name="now"/>, and with a title that is still, or ends with ", "
    /// and, the bars title of its place in <paramref name="was"/>, in either language (<see cref="BarsTitle"/>: «bars 1–8»,
    /// the form's «Section A, bars 1–8», a confirmed section's «Part 2, bars 41–80»), that ending titled by its bars now in
    /// that language; a title the player gave stays.
    /// </summary>
    internal Bookmark At(TickSpan span, MeterMap was, MeterMap now)
    {
        foreach (Words words in s_languages)
        {
            string bars = BarsTitle(was, Span, words);
            if (Title == bars || Title.EndsWith(", " + bars, StringComparison.Ordinal))
            {
                return this with { Span = span, Title = string.Concat(Title.AsSpan(0, Title.Length - bars.Length), BarsTitle(now, span, words)) };
            }
        }

        return this with { Span = span };
    }
}