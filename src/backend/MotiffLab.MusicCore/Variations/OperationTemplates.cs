using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Variations;

/// <summary>
/// The opening sentence of a step's explanation, one template per operation (S1-E4). Each template
/// reads only the diff, the key and the meter, never the parameters the step was asked for, so it
/// states what happened to the notes; when the diff does not have the template's shape it says
/// nothing and the shared sentences of <see cref="VariationFacts"/> stand alone.
/// </summary>
/// <remarks>
/// One file per family of operations: rhythm, articulation, density and accents (<see cref="RhythmTemplates"/>);
/// the melody's intervals, direction, passing notes and ornaments (<c>OperationTemplates.Melody.cs</c>); accompaniment, bass, voicing,
/// simplifying and harmony (<see cref="TextureTemplates"/>); and a step by hand (<c>.ByHand.cs</c>). This file holds the dispatch
/// and the places, beats and lists every template writes.
/// </remarks>
internal static partial class OperationTemplates
{
    /// <summary>The template's sentence for <paramref name="operation"/>, or null when it has none or the diff does not fit it.</summary>
    /// <param name="operation">A catalogue id; a chain of steps (ids joined by " › ") has no template.</param>
    public static string? Lead(
        string operation,
        IReadOnlyList<NoteChange> changes,
        MotifTexture before,
        MotifTexture after,
        MusicalKey? key,
        MeterMap meter,
        Words words = default)
    {
        ArgumentNullException.ThrowIfNull(changes);
        ArgumentNullException.ThrowIfNull(before);
        ArgumentNullException.ThrowIfNull(after);
        ArgumentNullException.ThrowIfNull(meter);
        return operation switch
        {
            RhythmReshape.OperationId => RhythmTemplates.Anticipated(changes, meter, words) ?? RhythmTemplates.Dotted(changes, meter, words),
            IntervalReshape.OperationId => Reshaped(before, after, key, words),
            ChangeDirection.OperationId => Turned(before, after, key, words),
            HandEdit.OperationId => Edited(changes, before, after, meter, words),
            Articulation.OperationId => RhythmTemplates.Articulated(changes, words),
            AccompanimentPattern.OperationId => TextureTemplates.Repatterned(before, after, meter, words),
            DensityAndRests.OperationId => RhythmTemplates.Densified(changes, before, after, words),
            BassPattern.OperationId => TextureTemplates.Rebassed(before, after, meter, key, words),
            Ornament.OperationId => Ornamented(before, after, key, words),
            AccentShift.OperationId => RhythmTemplates.Accented(changes, words),
            VoicingAndRegister.OperationId => TextureTemplates.Revoiced(changes, before, after, key, meter, words),
            Simplify.OperationId => TextureTemplates.Simplified(changes, before, after, words),
            PassingNotes.OperationId => Filled(before, after, key, words),
            Reharmonise.OperationId => TextureTemplates.Reharmonised(changes, before, after, key, meter, words),
            _ => null,
        };
    }

    /// <summary>The notes of <paramref name="after"/> whose ids <paramref name="before"/> does not have: the notes added; the other way round, the notes removed.</summary>
    internal static Note[] Added(MotifTexture before, MotifTexture after) =>
        [.. after.Notes.Where(note => !before.Notes.Any(other => other.Id == note.Id))];

    /// <summary>What a note is for comparing two versions of a passage whose ids may differ: its onset, length and pitch.</summary>
    internal static (long Onset, long Duration, int Pitch) Shape(Note note) => (note.Span.Onset.Value, note.Span.Duration, note.Pitch.MidiNumber);

    /// <summary>Whether the melody is note for note the same, by <see cref="Shape"/>.</summary>
    internal static bool MelodyHeld(MotifTexture before, MotifTexture after) =>
        before.Melody.Select(Shape).SequenceEqual(after.Melody.Select(Shape));

    /// <summary>From the first onset to the last end of a passage's notes.</summary>
    internal static TickSpan SpanOf(MotifTexture texture) =>
        TickSpan.FromBounds(texture.Notes.Min(static note => note.Span.Onset), texture.Notes.Max(static note => note.Span.End));

    /// <summary>"3 notes", "3 ноты": a count of notes in the language.</summary>
    internal static string NotesIn(int count, Words w) => w.Say("variations.operationTemplates.notes", ("count", count));

    /// <summary>"beat 2 of bar 1", or "1 sixteenth after beat 2 of bar 1" off the beat; "доля 2 такта 1", "1 шестнадцатая после доли 2 такта 1".</summary>
    internal static string Place(Tick onset, MeterMap meter, Words w)
    {
        MetricPosition position = meter.ToPosition(onset);
        return position.BeatOffset == 0
            ? w.Say("variations.operationTemplates.beatOfBar", ("beat", position.Beat), ("bar", position.Bar))
            : w.Say("variations.operationTemplates.afterBeatOfBar", ("length", VariationFacts.Length(position.BeatOffset, w)), ("beat", position.Beat), ("bar", position.Bar));
    }

    /// <summary>
    /// "beat 2 of bar 1", "beats 2, 3 and 4 of bar 1 and beat 1 of bar 2", from the meter, in order;
    /// in a bar with a position off the beat, each is named on its own: "beat 1 of bar 1 and 1 eighth
    /// after beat 1 of bar 1"; in Russian "доли 2 и 3 такта 1".
    /// </summary>
    public static string Beats(IEnumerable<Tick> onsets, MeterMap meter, Words words)
    {
        ArgumentNullException.ThrowIfNull(onsets);
        ArgumentNullException.ThrowIfNull(meter);
        Words w = words;
        string[] bars = [.. onsets
            .Distinct()
            .Order()
            .Select(meter.ToPosition)
            .GroupBy(static position => position.Bar)
            .SelectMany(bar =>
            {
                if (bar.Any(static position => position.BeatOffset != 0))
                {
                    return bar.Select(position => position.BeatOffset == 0
                        ? w.Say("variations.operationTemplates.beatOfBar", ("beat", position.Beat), ("bar", position.Bar))
                        : w.Say("variations.operationTemplates.afterBeatOfBar", ("length", VariationFacts.Length(position.BeatOffset, w)), ("beat", position.Beat), ("bar", position.Bar)));
                }

                int[] beats = [.. bar.Select(static position => position.Beat)];
                return [beats.Length == 1
                    ? w.Say("variations.operationTemplates.firstBeatOfBar", ("first", beats[0]), ("key", bar.Key))
                    : w.Say("variations.operationTemplates.beatsOfBar", ("list", List(beats.Select(static beat => $"{beat}"), w)), ("key", bar.Key))];
            })];
        return List(bars, w);
    }

    private static string List(IEnumerable<string> items, Words w)
    {
        string[] all = [.. items];
        return all.Length <= 1 ? string.Concat(all) : w.Joined(all);
    }
}