using System.Globalization;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Analysis.CharacterAnalyzer;
using static MotiffLab.MusicCore.Analysis.MotifAnalyzer;
using static MotiffLab.MusicCore.Analysis.TextureReader;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// The character facts as sentences (S1-A5): texture, tempo, density, register, velocity, articulation
/// and syncopation share, written from the measures of <see cref="CharacterAnalyzer"/> and <see cref="TextureReader"/>.
/// Nothing is measured here; the selection's notes are read only to name the places a measure points at.
/// </summary>
internal static class CharacterFacts
{
    private static string NotationLengthsBasis(Words w) => w.Say("analysis.character.aNotationFileGivesWritten");

    internal static MotifFact TextureFact(TextureMeasure measure, Words w)
    {
        if (measure.SingleLine)
        {
            return new MotifFact("character.texture", FactLens.Character, FactCertainty.Detected,
                w.Say("analysis.character.textureOneLineWithNo"),
                w.Say("analysis.character.detectedNoTwoNotesSound"))
            {
                Brief = w.Say("analysis.character.oneLineWithNoAccompaniment"),
                Places = [FactPlace.Of(w.Say("analysis.character.theLine"), measure.Upper)],
            };
        }

        bool byHands = measure.ByHands;
        Note[] upper = measure.Upper;
        Note[] lower = measure.Lower;
        Accompaniment kind = measure.Kind;
        string upperText = measure.InChords ? w.Say("analysis.character.aMelodyInChords") : w.Say("analysis.character.aMelody");
        string hand = byHands ? w.Say("analysis.character.inTheLeftHand") : "";
        string texture1 = kind switch
        {
            Accompaniment.BrokenChords => w.Say("analysis.character.overBrokenChords", ("upperText", upperText), ("hand", hand)),
            Accompaniment.BlockChords => w.Say("analysis.character.overChords", ("upperText", upperText), ("hand", hand)),
            Accompaniment.BassLine => w.Say("analysis.character.overABassLine", ("upperText", upperText), ("hand", hand)),
            Accompaniment.LongNotes => w.Say("analysis.character.overLongBassNotes", ("upperText", upperText), ("hand", hand)),
            _ => w.Say("analysis.character.aMelodyOnTopOf"),
        };

        string interplay = measure.Interplay switch
        {
            Interplay.TakeTurns => w.Say("analysis.character.theTwoPartsTakeTurns"),
            Interplay.Together => w.Say("analysis.character.theTwoPartsSoundTogether"),
            _ => "",
        };

        string gives = kind switch
        {
            Accompaniment.BrokenChords => w.Say("analysis.character.theBrokenChordsKeepThe"),
            Accompaniment.BlockChords => w.Say("analysis.character.theChordsMarkTheBeats"),
            Accompaniment.BassLine => w.Say("analysis.character.aSecondLineAnswersThe"),
            Accompaniment.LongNotes => w.Say("analysis.character.theLongBassNotesHold"),
            _ => "",
        };

        string basis = byHands
            ? w.Say("analysis.character.inferredFromTheHandsThe")
            : w.Say("analysis.character.inferredTheMelodyIsThe");
        List<FactPlace> places = [FactPlace.Of(w.Say("analysis.melody.theMelody"), upper)];
        if (lower.Length > 0)
        {
            places.Add(FactPlace.Of(w.Say("analysis.character.theAccompaniment"), lower));
        }

        string sentence = char.ToUpperInvariant(texture1[0]) + texture1[1..];
        return new MotifFact("character.texture", FactLens.Character, FactCertainty.Inferred,
            w.Say("analysis.character.texture", ("texture1", texture1), ("interplay", interplay), ("gives", gives)), basis)
        {
            Brief = $"{sentence}.{gives}",
            Places = places,
        };
    }

    internal static MotifFact TempoFact(TempoMeasure measure, CharacterContext context, Words w)
    {
        PlaybackTempo start = measure.Start;
        IReadOnlyList<TempoPoint> changes = measure.Changes;
        if (context.TempoEstimated && changes.Count > 0)
        {
            // A tempo that follows the playing changes on every beat: its range and typical value say more than a list.
            int[] beats = [.. new[] { start.MicrosecondsPerQuarter }.Concat(changes.Select(change => change.Tempo.MicrosecondsPerQuarter)).Order()];
            string typical = Bpm(beats[beats.Length / 2], w), slowest = Bpm(beats[^1], w), fastest = Bpm(beats[0], w);
            return new MotifFact(
                "character.tempo",
                FactLens.Character,
                FactCertainty.Inferred,
                w.Say("analysis.character.theTempoFollowsThePlaying", ("typical", typical), ("slowest", slowest), ("fastest", fastest)),
                w.Say("analysis.character.workedOutFromTheNotes"));
        }

        // Each change is a place: from where it takes effect to the next change or the end of the selection.
        FactPlace[] places = [.. changes.Select(change => new FactPlace(TempoAt(change, w), change.Span, []))];
        bool assumed = context.TempoAssumed && measure.AtFirst;
        string startBpm = Bpm(start.MicrosecondsPerQuarter, w);
        string text;
        string? brief = null;
        if (changes.Count == 0)
        {
            text = w.Say("analysis.character.theTempoStaysAtBpm", ("startBpm", startBpm));
        }
        else
        {
            int[] values = [start.MicrosecondsPerQuarter, .. changes.Select(change => change.Tempo.MicrosecondsPerQuarter)];
            string list = w.Listed([.. changes.Select(change => TempoAt(change, w))], MaxListed, "; ", "; ");
            text = w.Say(
                "analysis.character.theTempoStartsAtBpm", ("startBpm", startBpm), ("changesCount", changes.Count), ("list", list), ("bpm", Bpm(values.Max(), w)),
                ("bpm2", Bpm(values.Min(), w)));
            brief = w.Say("analysis.character.theTempoChangesTimesFrom", ("changesCount", changes.Count), ("bpm", Bpm(values.Max(), w)), ("bpm2", Bpm(values.Min(), w)));
        }

        string basis = start.Source == TempoSource.Player
            ? w.Say("analysis.character.theTempoYouSetFor")
            : w.Say("analysis.character.readFromTheFilesTempo");

        MotifFact fact = context.TempoEstimated && measure.AtFirst
            ? new MotifFact("character.tempo", FactLens.Character, FactCertainty.Inferred, text, w.Say("analysis.character.workedOutFromTheNotesHeard"))
            : assumed
            ? new MotifFact("character.tempo", FactLens.Character, FactCertainty.Inferred, text, w.Say("analysis.character.theFileStatesNoTempo", ("startBpm", startBpm), ("basis", basis)))
            : new MotifFact("character.tempo", FactLens.Character, FactCertainty.Detected, text, basis);
        return fact with { Places = places, Brief = brief };
    }

    /// <summary>"92 BPM at bar 3 beat 1"; "92 BPM, такт 3 доля 1".</summary>
    private static string TempoAt(TempoPoint change, Words w) =>
        w.Say("analysis.character.bpmAt", ("bpm", Bpm(change.Tempo.MicrosecondsPerQuarter, w)), ("place", Place(change.At, w)));

    internal static MotifFact DensityFact(DensityMeasure measure, Note[] notes, Words w)
    {
        int noteCount = measure.Notes;
        int onsets = measure.Onsets;
        int beats = measure.Beats;
        int busiest = measure.Busiest;
        decimal perBeat = Ratio(onsets, beats);
        string onsetsPerBeat = w.Say("analysis.character.onsets", ("perBeat", w.Tenths(perBeat)));
        string text = w.Say("analysis.character.densityPerBeatOnsetsOver", ("onsetsPerBeat", onsetsPerBeat), ("onsets", onsets), ("beats", beats), ("busiest", busiest));
        if (noteCount > onsets)
        {
            decimal chordNotes = Ratio(noteCount, beats);
            string notesPerBeat = w.Say("analysis.character.notes", ("chordNotes", w.Tenths(chordNotes)));
            text += w.Say("analysis.character.countingEveryNoteOfA", ("notesPerBeat", notesPerBeat));
        }

        return new MotifFact(
            "character.density",
            FactLens.Character,
            FactCertainty.Detected,
            text,
            w.Say("analysis.character.countedOverTheBeatsOf"))
        {
            Brief = w.Say("analysis.character.onAverageEachBeatHolds", ("onsetsPerBeat", onsetsPerBeat)),

            // Every beat that holds the most onsets, with the notes that start in it.
            Places = [.. measure.BusiestBeats.Select(beat => SlotPlace(w.Say("analysis.character.busiestBeat", ("place", Place(beat.At, w))), beat.Span, notes))],
        };
    }

    internal static MotifFact RegisterFact(RegisterMeasure measure, Note[] notes, MusicalKey key, Words w)
    {
        int low = measure.Low;
        int high = measure.High;
        int median = measure.Median;
        int above = measure.Above;
        int count = measure.Count;

        string middle = NoteNames.Name(60, 0, w.Notes, octave: false);
        string where = w.Say("analysis.character.everyNoteIsAtOr", ("sameAbove", above == count), ("middle", middle), ("noAbove", above == 0), ("above", above), ("count", count));
        string text = w.Say(
            "analysis.character.registerOnePitch", ("sameLow", low == high), ("low", key.Spell(low, w)), ("where", where), ("high", key.Spell(high, w)),
            ("high2", high - low), ("median", key.Spell(median, w)));
        return new MotifFact(
            "character.register",
            FactLens.Character,
            FactCertainty.Detected,
            text,
            w.Say("analysis.character.measuredOverEveryNoteOf", ("name", key.Name), ("key", key.NameIn(w))))
        {
            Brief = low == high
                ? null
                : w.Say("analysis.character.theNotesLieBetweenAnd", ("low", key.Spell(low, w)), ("high", key.Spell(high, w)), ("where", where)),
            Places = low == high ? ExtremePlaces(notes, measure, key, w) : [.. ExtremePlaces(notes, measure, key, w), FactPlace.Of(w.Say("analysis.character.middlePitch", ("median", key.Spell(median, w))), notes.Where(note => note.Pitch.MidiNumber == median))],
        };
    }

    internal static MotifFact VelocityFact(VelocityMeasure measure, Note[] notes, bool fromNotation, Words w)
    {
        int low = measure.Low;
        int high = measure.High;
        string text = low == high
            ? w.Say("analysis.character.everyNoteIsEquallyLoud", ("low", low))
            : w.Say("analysis.character.velocityToMedianOnThe", ("low", low), ("high", high), ("median", measure.Median));
        string basis = fromNotation
            ? w.Say("analysis.character.readFromTheNotesA", ("defaultVelocity", MusicXmlImport.DefaultVelocity))
            : w.Say("analysis.character.readFromTheNotesMidi");
        int median = measure.Median;
        FactPlace[] places = low == high
            ? []
            :
            [
                FactPlace.Of(w.Say("analysis.character.lowestVelocity", ("low", low)), notes.Where(note => note.Velocity == low)),
                FactPlace.Of(w.Say("analysis.character.highestVelocity", ("high", high)), notes.Where(note => note.Velocity == high)),
                FactPlace.Of(w.Say("analysis.character.medianVelocity", ("median", median)), notes.Where(note => note.Velocity == median)),
            ];
        return new MotifFact("character.velocity", FactLens.Character, FactCertainty.Detected, text, basis)
        {
            Places = places,
            Brief = low == high
                ? null
                : w.Say("analysis.character.theNotesRangeInLoudness", ("low", low), ("high", high)),
        };
    }

    internal static MotifFact ArticulationFact(ArticulationMeasure measure, bool fromNotation, Words w)
    {
        IReadOnlyList<decimal> percents = measure.Percents;
        string measuredBasis = w.Say("analysis.character.measuredAsEachNotesLength");
        string basis = fromNotation ? measuredBasis + NotationLengthsBasis(w) : measuredBasis;
        if (percents.Count == 0)
        {
            return new MotifFact("character.articulation", FactLens.Character, FactCertainty.Detected, w.Say("analysis.character.articulationCannotBeMeasuredEvery"), basis);
        }

        int held = measure.Held;
        int detached = measure.Detached;
        string text = w.Say(
            "analysis.character.articulationNotesSoundForOf", ("percent", Percent(percents.Sum(), percents.Count)), ("held", held), ("percentsCount", percents.Count),
            ("detached", detached));

        // The two sets the text counts: the notes held until the next onset, and the detached ones.
        var places = new List<FactPlace>();
        if (held > 0)
        {
            places.Add(FactPlace.Of(w.Say("analysis.character.untilTheNextOnset"), measure.Measured.Where((note, i) => percents[i] == 100m)));
        }

        if (detached > 0)
        {
            places.Add(FactPlace.Of(w.Say("analysis.character.lessThanHalf"), measure.Measured.Where((note, i) => percents[i] < DetachedPercent)));
        }

        return new MotifFact("character.articulation", FactLens.Character, FactCertainty.Detected, text, basis)
        {
            Places = places,
            Brief = w.Say("analysis.character.onAverageANoteSounds", ("percent", Percent(percents.Sum(), percents.Count))),
        };
    }

    internal static MotifFact SyncopationShareFact(List<Syncopation> syncopations, int onsets, bool offGrid, Words w)
    {
        int syncopated = syncopations.Count;
        // A single onset is named as the only one, never counted as «ни в одной из 1 атаки» (v1.12 review).
        string text = onsets == 1
            ? syncopated == 0
                ? w.Say("analysis.character.theOnlyOnsetIsNot")
                : w.Say("analysis.character.theOnlyOnsetIsSyncopated")
            : syncopated == 0
                ? w.Say("analysis.character.noneOfTheOnsetsIs", ("onsets", onsets))
                : w.Say("analysis.character.ofOnsetsAreSyncopated", ("syncopated", syncopated), ("onsets", onsets), ("percent", Percent(syncopated * 100m, onsets)));
        string basis = w.Say("analysis.character.onsetsCountedWithTheSame", ("syncopationBasis", SyncopationBasis(w)));
        MotifFact fact = offGrid
            ? new MotifFact("character.syncopation", FactLens.Character, FactCertainty.Uncertain, text, basis + PerformanceBasis(w))
            : new MotifFact("character.syncopation", FactLens.Character, FactCertainty.Detected, text, basis);
        return fact with { Places = SyncopationPlaces(syncopations, w) };
    }

    /// <summary>Quarter notes per minute, to a tenth: "96", "92.3".</summary>
    private static string Bpm(int microsecondsPerQuarter, Words w) =>
        w.Decimal(Math.Round(60_000_000m / microsecondsPerQuarter, 1, MidpointRounding.AwayFromZero));

    /// <summary>A ratio to a tenth: 2.5.</summary>
    private static decimal Ratio(int count, int of) =>
        Math.Round((decimal)count / of, 1, MidpointRounding.AwayFromZero);

    /// <summary>A whole percentage of a total over a count.</summary>
    private static string Percent(decimal total, int count) =>
        Math.Round(total / count, 0, MidpointRounding.AwayFromZero).ToString("0", CultureInfo.InvariantCulture);
}