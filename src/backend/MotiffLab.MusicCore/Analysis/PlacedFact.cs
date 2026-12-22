namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// One fact of how a view was made, with the places it names: the guitar version's (the Insights group «Гитара») and the
/// fingering's («Как подобрана аппликатура»).
/// </summary>
/// <param name="Id">Stable for the kind of fact, "guitar.capo", "fingering.passings".</param>
/// <param name="Text">What was done, in a sentence: only what the engine computed and the view shows.</param>
internal sealed record PlacedFact(string Id, string Text, IReadOnlyList<FactPlace> Places)
{
    /// <summary>The text for a screen reader, where <see cref="Text"/> writes a bar as a screen of version 2.0 does (<see cref="BarText"/>); null where the text is said as it is.</summary>
    public string? Spoken { get; init; }
}