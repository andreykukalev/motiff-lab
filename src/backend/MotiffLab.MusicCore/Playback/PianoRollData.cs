using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Playback;

/// <summary>
/// Packs a piece into the flat arrays the piano roll reads (<c>RollPayload</c> in
/// <c>Scripts/roll/roll-model.ts</c> in the web app, the same in the iPad app through the facade's <c>roll</c>): per note its onset, duration, pitch, track, voice, hand and
/// what is inferred about it; per bar its onset, duration, beat length and number.
/// </summary>
internal static class PianoRollData
{
    public const int HandNone = 0;
    public const int HandLeft = 1;
    public const int HandRight = 2;

    public const int FlagNoteInferred = 1;
    public const int FlagHandInferred = 2;

    public static RollPayload Create(IReadOnlyList<Note> notes, PlaybackScore score)
    {
        string[] ids = new string[notes.Count];
        long[] packed = new long[notes.Count * 7];
        for (int i = 0; i < notes.Count; i++)
        {
            Note note = notes[i];
            ids[i] = note.Id;
            packed[7 * i] = note.Span.Onset.Value;
            packed[(7 * i) + 1] = note.Span.Duration;
            packed[(7 * i) + 2] = note.Pitch.MidiNumber;
            packed[(7 * i) + 3] = note.Track;
            packed[(7 * i) + 4] = note.Voice ?? 0;
            packed[(7 * i) + 5] = note.Hand?.Value switch
            {
                Hand.Left => HandLeft,
                Hand.Right => HandRight,
                _ => HandNone,
            };
            packed[(7 * i) + 6] = (IsCertain(note.Attribution) ? 0 : FlagNoteInferred)
                | (note.Hand is null || IsCertain(note.Hand.Attribution) ? 0 : FlagHandInferred);
        }

        long[] bars = new long[score.Bars.Count * 4];
        for (int i = 0; i < score.Bars.Count; i++)
        {
            PlaybackBar bar = score.Bars[i];
            bars[4 * i] = bar.Span.Onset.Value;
            bars[(4 * i) + 1] = bar.Span.Duration;
            bars[(4 * i) + 2] = bar.BeatTicks;
            bars[(4 * i) + 3] = bar.Number;
        }

        return new RollPayload(ids, packed, bars, score.End.Value);
    }

    /// <summary>
    /// The names the roll writes (0018 section 4), spelled as the score spells them: each note's for the key signature in
    /// force where it starts, and every row's for each key signature, so the rows read in the key of the place in view.
    /// Before the first key signature, and in a piece without any, notes are spelled for the first one or C major.
    /// </summary>
    /// <remarks>
    /// The names inside the notes and on the keys leave the octave out (testing item 13): the roll shows it once, in a band at
    /// its side, named in words ("octave 4", "первая октава"), one per MIDI octave from −1 to 9. The voices the file says
    /// are upper and lower are named so (<see cref="VoiceNames"/>, #330).
    /// </remarks>
    /// <param name="spelling">For notes moved to another key (version 1.10): each note's name as the score writes it; the rows stay the keys'.</param>
    public static RollNames Names(IReadOnlyList<Note> notes, IReadOnlyList<KeyChange> keys, NoteNaming naming, Words words, TransposedSpelling? spelling = null)
    {
        KeyChange[] ordered = [.. keys.OrderBy(key => key.At)];
        Func<Note, SpelledPitch> spelled = Spelled(keys, spelling);
        string[] Spell(bool octave) => [.. notes.Select(note => NoteNames.Name(spelled(note), naming, octave))];
        KeyChange[] rows = ordered.Length == 0 ? [new KeyChange(Tick.Zero, 0)] : ordered;
        string[][] Rows(bool octave) =>
            [.. rows.Select(key => Enumerable.Range(0, Pitch.MaxMidiNumber + 1).Select(pitch => NoteNames.Name(pitch, key.Fifths, naming, octave)).ToArray())];
        return new RollNames(
            Spell(octave: true),
            [.. rows.Select(key => key.At.Value)],
            Rows(octave: true),
            Spell(octave: false),
            Rows(octave: false),
            [.. Enumerable.Range(0, (Pitch.MaxMidiNumber / 12) + 1).Select(octave => NoteNames.OctaveOf(octave * 12, words))],
            VoiceNames.Of(notes, words));
    }

    /// <summary>
    /// How the score writes each note, for the roll's names and the reading's reference notes alike: for the key signature
    /// in force at its onset (the first one, or C major, before the first), or as <paramref name="spelling"/> writes a
    /// note moved to another key.
    /// </summary>
    public static Func<Note, SpelledPitch> Spelled(IReadOnlyList<KeyChange> keys, TransposedSpelling? spelling = null)
    {
        KeyChange[] ordered = [.. keys.OrderBy(key => key.At)];
        int FifthsAt(Tick at)
        {
            int fifths = ordered.Length == 0 ? 0 : ordered[0].Fifths;
            foreach (KeyChange key in ordered)
            {
                if (key.At > at)
                {
                    break;
                }

                fifths = key.Fifths;
            }

            return fifths;
        }

        return note => spelling is null ? PitchSpeller.Spell(note.Pitch.MidiNumber, FifthsAt(note.Span.Onset)) : spelling.Spell(note, FifthsAt(note.Span.Onset));
    }

    /// <summary>Imported and player-confirmed values are facts; detected and inferred ones are marked (decision record 0004).</summary>
    public static bool IsCertain(Attribution attribution) =>
        attribution.Provenance is Provenance.Imported or Provenance.UserConfirmed or Provenance.UserEdited;
}

internal sealed record RollPayload(string[] Ids, long[] Notes, long[] Bars, long End);

/// <summary>
/// The names the roll writes: one per note, and per key signature (from its tick) one per row, MIDI 0 to 127; the same without
/// the octave (<paramref name="Short"/>, <paramref name="ShortRows"/>), each octave's name in words, MIDI octave −1 first,
/// and the voices named for a player (<paramref name="Voices"/>).
/// </summary>
internal sealed record RollNames(string[] Notes, long[] KeyTicks, string[][] Rows, string[] Short, string[][] ShortRows, string[] Octaves, IReadOnlyList<VoiceName> Voices);