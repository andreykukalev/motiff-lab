using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The sentences every lens of <c>MotifAnalyzer</c> shares: the key fact, the hand's inference carried into each fact,
/// and a position as a place label. The lenses' own sentences are in <c>.Melody.Facts</c>, <c>.Rhythm.Facts</c> and
/// <c>.Character.Facts</c>.
/// </summary>
internal static partial class MotifAnalyzer
{
    /// <summary>Detected facts become inferred when the hand that picked the motif's notes is inferred, but not what the musician named.</summary>
    internal static List<MotifFact> WithHand(List<MotifFact> facts, MotifSelection selection, Words w)
    {
        if (!selection.HandInferred)
        {
            return facts;
        }

        string handBasis = w.Say("analysis.facts.theHandIsInferredSo");
        return [.. facts.Select(fact => fact.Certainty == FactCertainty.Detected && fact.Named.Count == 0
            ? fact with { Certainty = FactCertainty.Inferred, Basis = handBasis + fact.Basis }
            : fact)];
    }

    private static MotifFact KeyFact(KeyReading key, Pieces.KeySignature? signature, Note[] notes, Words w)
    {
        int noteCount = notes.Length;
        int pitchClasses = PitchClassCount(notes);
        string name = key.Key.NameIn(w);
        string? runnerUp = key.RunnerUp?.NameIn(w);
        string thin = noteCount < MinNotesForKey || pitchClasses < MinPitchClassesForKey
            ? w.Say("analysis.facts.withNotesAndPitchClasses", ("noteCount", noteCount), ("pitchClasses", pitchClasses))
            : key.Certainty == FactCertainty.Uncertain ? w.Say("analysis.facts.fitsAlmostAsWell", ("runnerUp", runnerUp), ("runnerUp2", Words.Capitalize(runnerUp ?? ""))) : "";

        string basis = signature switch
        {
            { Own: true } => w.Say("analysis.facts.youNamedTheKey"),
            { Mode: not null } => w.Say("analysis.facts.theFileStatesTheKey", ("accidentals", w.Accidentals(signature.Fifths))),
            not null => w.Say("analysis.facts.theKeySignatureHasBut", ("accidentals", w.Accidentals(signature.Fifths)), ("name", name), ("runnerUp", runnerUp), ("thin", thin)),
            null => w.Say("analysis.facts.theFileHasNoKey", ("name", name), ("runnerUp", runnerUp), ("thin", thin)),
        };

        return new MotifFact("key", FactLens.Key, key.Certainty, w.Say("analysis.facts.key", ("name", name)), basis)
        {
            Named = key.Own ? [.. notes.Select(static note => note.Id)] : [],
        };
    }

    /// <summary>"bar 2 beat 1", or "bar 2 after beat 1" off the beat; "такт 2 доля 1", "такт 2 после доли 1".</summary>
    internal static string Place(MetricPosition position, Words w) => w.Say(
        "analysis.facts.barBeat", ("noBeatOffset", position.BeatOffset == 0), ("bar", position.Bar), ("beat", position.Beat));
}