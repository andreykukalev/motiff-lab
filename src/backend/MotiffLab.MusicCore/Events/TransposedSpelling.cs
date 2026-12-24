using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Events;

/// <summary>
/// How notes moved to another key are written (version 0.5, #351): each as the original note is spelled in its own key,
/// moved by the interval's letters. Für Elise's D♯ in A minor is F♯ in C minor and E♯ in B minor, where the key signature
/// alone would give G♭ and F. A section whose key had to be written enharmonically (nine sharps as three flats) moves by
/// one letter more or less. Each section moves by its own semitones (a draft's places, version 1.10), and a note moved
/// a whole octave or more on top (the guitar's melody folded into its range) is written as the same letter in its octave.
/// </summary>
internal sealed class TransposedSpelling
{
    private static readonly int[] s_natural = [0, 2, 4, 5, 7, 9, 11];

    private readonly Section[] _sections;

    /// <param name="sections">From each tick on: the key the notes were written in before, how many semitones and letters they move.</param>
    public TransposedSpelling(IEnumerable<(Tick At, int OriginalFifths, int Semitones, int Letters)> sections)
    {
        ArgumentNullException.ThrowIfNull(sections);
        _sections = [.. sections.Select(section => new Section(section.At, section.OriginalFifths, section.Semitones, section.Letters)).OrderBy(section => section.At)];
        if (_sections.Length == 0 || _sections.Any(section => Math.Abs(section.OriginalFifths) > 7))
        {
            throw new ArgumentException("At least one section, each in a key of seven sharps or flats at most.", nameof(sections));
        }
    }

    /// <summary>The letters a moved note is written with; the key of <paramref name="fifths"/> spells it where moving cannot.</summary>
    internal SpelledPitch Spell(Note note, int fifths)
    {
        int moved = note.Pitch.MidiNumber;
        Section section = SectionAt(note.Span.Onset);
        // Only the letter of the note before matters: its octave comes from where the note is now.
        SpelledPitch original = PitchSpeller.Spell(60 + (((moved - section.Semitones) % 12) + 12) % 12, section.OriginalFifths);
        int letter = (original.Octave * 7) + original.Step + section.Letters;
        int step = ((letter % 7) + 7) % 7;
        int octave = (letter - step) / 7;
        int alter = moved - ((12 * (octave + 1)) + s_natural[step]);
        // The note's octave: the interval's, and any it moved besides (kept in the MIDI range, folded for the guitar).
        int octaves = (int)Math.Round(alter / 12.0, MidpointRounding.AwayFromZero);
        alter -= 12 * octaves;
        return Math.Abs(alter) <= 2 ? new SpelledPitch(step, alter, octave + octaves) : PitchSpeller.Spell(moved, fifths);
    }

    /// <summary>How many letters what is written at <paramref name="at"/> moves.</summary>
    internal int LettersAt(Tick at) => SectionAt(at).Letters;

    private Section SectionAt(Tick at) => _sections.LastOrDefault(candidate => candidate.At <= at) ?? _sections[0];

    private sealed record Section(Tick At, int OriginalFifths, int Semitones, int Letters);
}