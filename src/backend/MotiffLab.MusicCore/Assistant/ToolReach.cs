using MotiffLab.MusicCore.Assistant.Context;

namespace MotiffLab.MusicCore.Assistant;

/// <summary>
/// How far the model's tools read for one question (decision record 0045, section 4): the place asked about and the places
/// the musician named in it. The notes of any other bar are refused here, in music-core, so what leaves the device does
/// not depend on what the model asks for; so are its range's facts, which name single notes by pitch and address. About the
/// whole piece the tools read its digest, and its chords and Check flags anywhere, its notes only at the places named.
/// </summary>
/// <param name="Place">The bars asked about; null for the whole piece.</param>
public sealed record ToolReach((int From, int To)? Place, QuestionPlaces Named)
{
    /// <summary>Whether every one of the bars is in the place or in a place named.</summary>
    internal bool HoldsNotes(int from, int to) => Enumerable.Range(from, to - from + 1).All(bar =>
        (Place is { } place && bar >= place.From && bar <= place.To) || (!Named.TooLong && Named.Bars.Contains(bar)));

    /// <summary>Why a tool may not read these bars, or null; with <paramref name="notes"/> false, it tells no note's pitch.</summary>
    internal string? Refusal(int from, int to, bool notes, Words words) =>
        (!notes && Place is null) || HoldsNotes(from, to)
            ? null
            : words.T(
                $"{words.Bars(from, to)}: only the place asked about and the places the musician names in the question are read. Answer from the facts you have, or ask the musician to name the bars.",
                $"{words.Bars(from, to)}: читаются только место, о котором спрашивают, и места, которые музыкант назвал в вопросе. Ответьте по известным фактам или попросите назвать такты.");
}