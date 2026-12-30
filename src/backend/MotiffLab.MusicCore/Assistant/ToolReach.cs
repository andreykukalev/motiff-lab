using MotiffLab.MusicCore.Assistant.Context;

namespace MotiffLab.MusicCore.Assistant;

/// <summary>
/// How far the model's tools read for one question (decision record 0045, section 4): the places asked about and the places
/// the musician named in it. The notes of any other bar are refused here, in music-core, so what leaves the device does
/// not depend on what the model asks for; so are its range's facts, which name single notes by pitch and address. About the
/// whole piece they read all of it, for all its notes go with the question.
/// </summary>
/// <param name="Places">The bars of each place asked about; none for the whole piece.</param>
public sealed record ToolReach(IReadOnlyList<(int From, int To)> Places, QuestionPlaces Named)
{
    /// <summary>Whether every one of the bars is in a place asked about or named.</summary>
    internal bool HoldsNotes(int from, int to) => Places.Count == 0 || Enumerable.Range(from, to - from + 1).All(bar =>
        Places.Any(place => bar >= place.From && bar <= place.To) || (!Named.TooLong && Named.Bars.Contains(bar)));

    /// <summary>Why a tool may not read these bars, or null.</summary>
    internal string? Refusal(int from, int to, Words words) =>
        HoldsNotes(from, to)
            ? null
            : words.T(
                $"{words.Bars(from, to)}: only the places asked about and the places the musician names in the question are read. Answer from the facts you have, or ask the musician to name the bars.",
                $"{words.Bars(from, to)}: читаются только места, о которых спрашивают, и места, которые музыкант назвал в вопросе. Ответьте по известным фактам или попросите назвать такты.");
}