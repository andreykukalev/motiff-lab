using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade.Sessions;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// ownReading.chord: what the sheet of one chord shows (brief 4.7.17; canvas B-18, O-05): the notes of the place, what the app
/// says of them and why, the musician's own chord, and the other places with the same notes. It only reads.
/// </summary>
internal static class OwnChordSheet
{
    private const int Fifth = 7;

    /// <summary>
    /// {"notes": [{"pitchClass", "name"}] that sound in the place, from the lowest up; "sounding": their MIDI numbers, each once, from
    /// the lowest up; "app": the chord the app reads there ("E"), or null when it names none; "why": what it says of it, in a sentence;
    /// "first": the chord the sheet opens with, {"step", "alter", "type"}: the musician's, else the app's, else one on the lowest note
    /// (<see cref="Suggested"/>), which is no reading and is set by nobody; "types": the kinds of chord, [{"type", "title", "suffix"}];
    /// "own": the musician's chord on the place (the first, where it holds several), or null; "same": the other places with exactly these
    /// notes (<see cref="SameNotes"/>), each its place (<see cref="OwnReadingAnswer.Place"/>) with "app", "own" (the symbol of theirs
    /// there, or null), but those whose chord, theirs or else the app's, is this one already: an offer, which changes nothing until
    /// ownReading.edit's "chord" is sent with the places the musician tapped}.
    /// </summary>
    public static string Write(SessionPiece state, KeyView view, TickSpan place)
    {
        OwnReading own = state.Project.OwnReading;
        PieceDna harmony = state.Doubt().On(PieceDna.HarmonyOf(state.Notes, state.Piece.Meter, state.Piece.Keys, state.Piece.End));
        OwnChord? chord = OwnAt(place);
        DnaChord? app = AppChord(harmony, state.Piece.Meter, place);
        TickSpan[] same = [.. SameNotes.Elsewhere(state.Notes, state.Piece.Meter, place, state.Piece.End)
            .Where(other => chord is null || Said(other) != chord.Chord)];
        MusicalKey key = Moved(own.KeyAt(place.Onset)?.Key ?? harmony.Keys.LastOrDefault(each => each.Span.Onset <= place.Onset)?.Key ?? MusicalKey.CMajor);
        int[] sounding = [.. SameNotes.Sounding(state.Notes, place).Select(pitchClass => (pitchClass + view.Semitones + 12) % 12)];
        return Answer.Write(json =>
        {
            OwnReadingAnswer.List(json, "notes", sounding, pitchClass =>
            {
                json.WriteNumber("pitchClass", pitchClass);
                json.WriteString("name", key.SpellClass(pitchClass));
            });
            json.WriteStartArray("sounding");
            foreach (int midi in state.Notes.Where(note => note.Span.Overlaps(place)).Select(note => note.Pitch.MidiNumber + view.Semitones).Distinct().Order())
            {
                json.WriteNumberValue(midi);
            }

            json.WriteEndArray();
            json.WriteString("app", Symbol(app));
            json.WriteString("why", Why(Symbol(app), sounding, key, state.Words));
            json.WriteStartObject("first");
            Fields(json, chord is not null ? view.Moved(chord) : app is not null ? Read(app) : Suggested(sounding, key));
            json.WriteEndObject();
            OwnReadingAnswer.List(json, "types", Enum.GetValues<ChordQuality>().Select(static quality => new ChordLabel(0, quality).Type), type =>
            {
                json.WriteString("type", ChordReference.Id(type));
                OwnReadingAnswer.Kind(json, type, state.Words);
            });
            if (chord is null)
            {
                json.WriteNull("own");
            }
            else
            {
                json.WriteStartObject("own");
                OwnReadingAnswer.Place(json, chord.Span, state);
                OwnReadingAnswer.Chord(json, view.Moved(chord), state.Words);
                json.WriteEndObject();
            }

            OwnReadingAnswer.List(json, "same", same, other =>
            {
                OwnReadingAnswer.Place(json, other, state);
                json.WriteString("app", Symbol(AppChord(harmony, state.Piece.Meter, other)));
                json.WriteString("own", OwnAt(other) is { } theirs ? view.Moved(theirs).Symbol : null);
            });
        });

        MusicalKey Moved(MusicalKey of) => new(Transposition.Moved(of.Fifths, view.Semitones), of.Mode);

        OwnChord? OwnAt(TickSpan at) => own.Chords.FirstOrDefault(each => each.Span.Overlaps(at));

        // The musician's word on a place comes before the app's.
        ChordLabel? Said(TickSpan at) => OwnAt(at) is { } theirs ? theirs.Chord : AppChord(harmony, state.Piece.Meter, at)?.Chord;

        OwnChord Read(DnaChord named) => On(Moved(named.Key), named.Chord.Root + view.Semitones, named.Chord.Quality);

        string? Symbol(DnaChord? named) => named is null ? null : Read(named).Symbol;
    }

    /// <summary>The chord the app names in the bars of <paramref name="place"/>; null when it names none there, or not the same in each.</summary>
    private static DnaChord? AppChord(PieceDna harmony, MeterMap meter, TickSpan place)
    {
        int[] asked = OwnPlaces.Bars(meter, place);
        DnaChord[] bars = [.. harmony.Harmony.Where(chord => asked.Contains(chord.Bar))];
        return bars.Length == asked.Length && bars.All(chord => chord.Clear && chord.Chord == bars[0].Chord) ? bars[0] : null;
    }

    /// <summary>
    /// The chord an unnamed place's sheet opens with, for the musician to change: on the lowest note, with the third that sounds over it or
    /// else the one of the <paramref name="key"/> (major on the fifth step of a minor key, its dominant); C major where nothing sounds.
    /// </summary>
    private static OwnChord Suggested(int[] sounding, MusicalKey key)
    {
        int root = sounding.Length > 0 ? sounding[0] : key.TonicPitchClass;
        bool major = Sounds(4) || (!Sounds(3) && (InScale(root + 4) || (key.Mode == KeyMode.Minor && root == (key.TonicPitchClass + Fifth) % 12)));
        return On(key, root, major ? ChordQuality.Major : ChordQuality.Minor);

        bool Sounds(int above) => sounding.Contains((root + above) % 12);

        // The scale's seven notes are seven fifths in a row from the one below the major key's tonic.
        bool InScale(int pitch) => Enumerable.Range(key.Fifths - 1, 7).Any(fifth => ((((fifth * Fifth) - pitch) % 12) + 12) % 12 == 0);
    }

    private static OwnChord On(MusicalKey key, int root, ChordQuality quality)
    {
        SpelledPitch spelled = PitchSpeller.Spell(60 + ((root + 12) % 12), key.Fifths);
        return new OwnChord(new TickSpan(Tick.Zero, 1), new SpelledName(spelled.Step, spelled.Alter), quality, default);
    }

    private static void Fields(Utf8JsonWriter json, OwnChord chord)
    {
        json.WriteNumber("step", chord.Root.Step);
        json.WriteNumber("alter", chord.Root.Alter);
        json.WriteString("type", ChordReference.Id(chord.Chord.Type));
    }

    /// <summary>What the app says of a place: the chord it reads, or why it gave it no name.</summary>
    private static string Why(string? app, int[] sounding, MusicalKey key, Words words)
    {
        string names = words.Joined([.. sounding.Select(pitchClass => key.Spell(60 + pitchClass, words))]);
        return app is not null ? words.Say("facade.chordSheet.named", ("symbol", app))
            : sounding.Length switch
            {
                0 => words.Say("facade.chordSheet.nothingSounds"),
                1 => words.Say("facade.chordSheet.oneNote", ("names", names)),
                2 => words.Say("facade.chordSheet.noThird", ("names", names)),
                _ => words.Say("facade.chordSheet.notSure", ("names", names)),
            };
    }
}
