using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The selection's facts of how it is played (v1.16, «Как сыграть»): what each hand plays (<see cref="HandFigures"/>) and
/// where the work is (<see cref="PieceWork.SelectionFact"/>), both in the character lens. Apart from
/// <see cref="MotifAnalyzer.AnalyzeCharacter"/> because they read the harmony, the musician's phrases and the piece's usual tempo.
/// </summary>
internal static class PlayingFacts
{
    /// <param name="notes">The notes of the piece: the hands are read over all of them, as the staves show them.</param>
    /// <param name="harmony">The selection's harmony, whose chords the figures name.</param>
    /// <param name="key">The key the chords are spelt in.</param>
    /// <param name="own">The musician's phrases, whose names name the places of work.</param>
    /// <param name="tempoTenths">The piece's usual tempo (<see cref="TempoProfile.Usual"/>); null, no places of work are measured.</param>
    /// <returns>The figures where any is named, then the places of work; empty when the selection has no notes.</returns>
    public static IReadOnlyList<MotifFact> Analyze(IReadOnlyList<Note> notes, MeterMap meter, MotifSelection selection, HarmonyAnalysis harmony, MusicalKey? key, OwnPhrases own, int? tempoTenths, Words words = default)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(selection);
        ArgumentNullException.ThrowIfNull(harmony);
        Note[] chosen = MotifAnalyzer.Chosen(notes, selection);
        if (chosen.Length == 0)
        {
            return [];
        }

        Dictionary<string, Hand> hands = StaffHands.Of(notes);
        var facts = new List<MotifFact>();
        MotifFact? figures = HandFigures.Fact(chosen, hands, meter, harmony.Chords, key, words);
        if (figures is not null)
        {
            facts.Add(figures);
        }

        if (tempoTenths is { } tempo)
        {
            facts.Add(PieceWork.SelectionFact(chosen, hands, meter, tempo, own, figures is not null, words));
        }

        return MotifAnalyzer.WithHand(facts, selection, words);
    }
}