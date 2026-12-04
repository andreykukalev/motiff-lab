using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// A piece moved to another key (version 0.5, #351, decision record 0027 section 10; a view by semitones since version 1.10):
/// the notes moved by <paramref name="Semitones"/>, their times, ids, hands and provenance unchanged; every key signature moved
/// by as many fifths; and how the moved notes are written. The piece itself is not changed: this is what a view shows and
/// plays, and what a draft keeps as a transposition step.
/// </summary>
/// <param name="Semitones">How far each note moved.</param>
/// <param name="Keys">The key signatures moved; none where the piece states none.</param>
internal sealed record TransposedPiece(int Semitones, IReadOnlyList<Note> Notes, IReadOnlyList<KeyChange> Keys, TransposedSpelling Spelling);

/// <summary>Transposition of a piece to another key of the same mode, or by semitones. Pure: the same piece and keys give the same result.</summary>
internal static class Transposition
{
    /// <summary>The semitones from one tonic to the other, the nearer way (−6 to +5): A minor to C minor is +3, to F♯ minor −3.</summary>
    public static int Semitones(MusicalKey from, MusicalKey to)
    {
        int up = Mod(to.TonicPitchClass - from.TonicPitchClass, 12);
        return up > 5 ? up - 12 : up;
    }

    /// <summary>
    /// The piece's <paramref name="notes"/>, in <paramref name="from"/> with its key signatures <paramref name="keys"/>, moved to
    /// <paramref name="to"/> the nearer way, its key signatures written as <paramref name="to"/> is (C♯ major, not D♭).
    /// </summary>
    /// <exception cref="ArgumentException">The keys are of different modes: changing the mode is not a transposition.</exception>
    public static TransposedPiece Of(IReadOnlyList<Note> notes, IEnumerable<KeyChange> keys, MusicalKey from, MusicalKey to) =>
        from.Mode == to.Mode
            ? Moving(notes, keys, Semitones(from, to), to.Fifths - from.Fifths)
            : throw new ArgumentException("A piece moves to a key of its own mode.", nameof(to));

    /// <summary>
    /// The piece's <paramref name="notes"/> with its key signatures <paramref name="keys"/> (none: no sharps or flats, and none
    /// written after the move either) moved by <paramref name="semitones"/>, each key signature as <see cref="Moved(int, int)"/>
    /// moves it: the view in another key (version 1.10) and a draft's transposition write the same signatures. A note that
    /// would leave the MIDI range moves an octave less (<see cref="Moved(Pitch, int)"/>).
    /// </summary>
    public static TransposedPiece By(IReadOnlyList<Note> notes, IEnumerable<KeyChange> keys, int semitones) => Moving(notes, keys, semitones, FifthsBy(semitones));

    /// <summary>
    /// The piece's <paramref name="notes"/> with the key signatures its source states (<paramref name="keys"/>) moved by
    /// <paramref name="semitones"/>, as <see cref="By(IReadOnlyList{Note}, IEnumerable{KeyChange}, int)"/> moves them; for notes
    /// <paramref name="heard"/> in a recording with none stated, written in the key worked out for the moved notes
    /// (<see cref="WrittenIn"/>), the one their page writes, from the key worked out for them before.
    /// </summary>
    public static TransposedPiece By(IReadOnlyList<Note> notes, IReadOnlyList<KeySignature> keys, int semitones, bool heard)
    {
        ArgumentNullException.ThrowIfNull(keys);
        if (MusicalKey.WorkedOut(heard, keys, notes) is not { } from)
        {
            return By(notes, keys.Select(static key => key.Written), semitones);
        }

        IReadOnlyList<Note> moved = [.. Moved(notes, semitones)];
        (Tick At, int Original, int Written, int Semitones)[] sections =
            [.. WrittenIn([(Tick.Zero, from.Fifths, Moved(from.Fifths, semitones), semitones)], MusicalKey.WorkedOut(heard, keys, moved))];
        return new TransposedPiece(semitones, moved, [new KeyChange(Tick.Zero, sections[0].Written)], Spelling(sections));
    }

    /// <summary>
    /// The <paramref name="sections"/> of notes heard with no key stated written in the key worked out for them as they are
    /// now (<paramref name="workedOut"/>, <see cref="MusicalKey.WorkedOut"/>), the key their page writes, not the one worked
    /// out before moved by the interval (D♭ major, not C♯): the view in another key and a draft write the same signature
    /// and letters; unchanged where no key was worked out.
    /// </summary>
    public static IEnumerable<(Tick At, int Original, int Written, int Semitones)> WrittenIn(
        IEnumerable<(Tick At, int Original, int Written, int Semitones)> sections, MusicalKey? workedOut) =>
        workedOut is { } key ? sections.Select(section => section with { Written = key.Fifths }) : sections;

    private static TransposedPiece Moving(IReadOnlyList<Note> notes, IEnumerable<KeyChange> keys, int semitones, int fifths)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(keys);
        KeyChange[] stated = [.. keys.OrderBy(key => key.At)];
        KeyChange[] original = stated.Length == 0 || stated[0].At > Tick.Zero ? [new KeyChange(Tick.Zero, 0), .. stated] : stated;
        KeyChange[] moved = [.. original.Select(key => new KeyChange(key.At, Written(key.Fifths + fifths)))];
        // A piece that states no key keeps none: its notes are spelled as C major's would be in the key moved to.
        return new TransposedPiece(
            semitones,
            [.. Moved(notes, semitones)],
            stated.Length == 0 ? [] : moved,
            Spelling(original.Zip(moved, (before, after) => (before.At, before.Fifths, after.Fifths, semitones))));
    }

    /// <summary>The notes moved by <paramref name="semitones"/>, nothing else about them changed (<see cref="Moved(Pitch, int)"/>).</summary>
    public static IEnumerable<Note> Moved(IEnumerable<Note> notes, int semitones) =>
        semitones == 0 ? notes : notes.Select(note => note with { Pitch = Moved(note.Pitch, semitones) });

    /// <summary>
    /// How moved notes are written: from each tick on, the key signature they were written in before, the one written now,
    /// and how far they moved (a draft's places each by their own, version 1.10).
    /// </summary>
    public static TransposedSpelling Spelling(IEnumerable<(Tick At, int Original, int Written, int Semitones)> sections) =>
        new(sections.Select(section => (section.At, section.Original, section.Semitones, Letters(section.Semitones, section.Written - section.Original))));

    /// <summary>
    /// The key signature of <paramref name="fifths"/> once its notes move by <paramref name="semitones"/>: as many fifths on
    /// as the interval is (seven semitones a fifth), a tritone the way the semitones go (six sharps more up, six flats more
    /// down), written as <see cref="Of"/> writes it. C major up two semitones is two sharps, D major up five is one, A minor
    /// up three is three flats, G major down a tritone five flats.
    /// </summary>
    public static int Moved(int fifths, int semitones) => Written(fifths + FifthsBy(semitones));

    /// <summary>The fifths a key moves by when its notes move by <paramref name="semitones"/>: −5 to +5, a tritone ±6 the way the semitones go.</summary>
    private static int FifthsBy(int semitones)
    {
        int on = Mod(7 * semitones, 12);
        return on == 6 ? 6 * Math.Sign(semitones) : on > 6 ? on - 12 : on;
    }

    /// <summary>A pitch moved by <paramref name="semitones"/>; one that would leave the MIDI range moves by whole octaves less.</summary>
    public static Pitch Moved(Pitch pitch, int semitones) => new(Within(pitch.MidiNumber + semitones));

    /// <summary>
    /// The letters an interval of <paramref name="semitones"/> moves, for a key moved by <paramref name="fifths"/>: a fifth is
    /// four letters, so the count is 4 × fifths modulo 7, taken the way the semitones go (a minor third up is two letters).
    /// </summary>
    internal static int Letters(int semitones, int fifths)
    {
        int residue = Mod(4 * fifths, 7);
        double target = semitones * 7.0 / 12.0;
        return residue + (7 * (int)Math.Round((target - residue) / 7.0, MidpointRounding.AwayFromZero));
    }

    /// <summary>Beyond seven sharps or flats a key is written as its enharmonic, twelve fifths round: one letter apart.</summary>
    private static int Written(int shifted) => shifted > 7 ? shifted - 12 : shifted < -7 ? shifted + 12 : shifted;

    private static int Within(int midiNumber) =>
        midiNumber > Pitch.MaxMidiNumber ? Within(midiNumber - 12) : midiNumber < 0 ? Within(midiNumber + 12) : midiNumber;

    private static int Mod(int value, int modulus) => ((value % modulus) + modulus) % modulus;
}