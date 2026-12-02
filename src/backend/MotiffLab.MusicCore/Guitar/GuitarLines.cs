using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Guitar;

/// <summary>Which line of the guitar version a note is in.</summary>
internal enum GuitarVoice
{
    Melody,
    Bass,
}

/// <summary>
/// A note of the guitar version: the piece's note, by its id, at the pitch and length the guitar plays it, its line, and how
/// many semitones it moved from the written pitch. Its attribution says how it was picked: the melody of a single line is
/// the piece's own, the top voice of chords and the bass are inferred (decision record 0038).
/// </summary>
internal sealed record GuitarNote(Note Note, GuitarVoice Voice, int Moved)
{
    public string Id => Note.Id;

    public int Pitch => Note.Pitch.MidiNumber;

    /// <summary>The pitch the piece writes.</summary>
    public int Written => Pitch - Moved;

    /// <summary>The same note at another pitch, the move counted on.</summary>
    public GuitarNote MovedBy(int semitones) => this with { Note = Note with { Pitch = new Pitch(Pitch + semitones) }, Moved = Moved + semitones };
}

/// <summary>The melody as the guitar plays it: its notes, the octave the whole line moved and whether it was a single line.</summary>
/// <param name="Shift">The semitones the whole line moved, a multiple of 12.</param>
/// <param name="SingleLine">True when no two notes of the piece sound at once, so the melody is every note and is read, not inferred.</param>
internal sealed record MelodyLine(IReadOnlyList<GuitarNote> Notes, int Shift, bool SingleLine)
{
    /// <summary>The notes moved by another octave than the line, on their own, to stay on the guitar.</summary>
    public IReadOnlyList<GuitarNote> Folded => [.. Notes.Where(note => note.Moved != Shift)];
}

/// <summary>
/// The lines of a guitar version, as the prototype measured them on Für Elise (2026-12-02): the melody is the top voice
/// (<see cref="MotifTexture"/>: the right hand's highest note at each onset), each note held at most to the next, moved by
/// the octave that puts most of it between G3 and F5 and each note left outside E3–A5 by its own octave; the bass is the
/// lowest note of each chord the harmony finder reads, one a chord in each bar, in the guitar's lowest octave.
/// </summary>
internal static class GuitarLines
{
    /// <summary>The melody's range, sounding: E3 to A5 (the guitar writes an octave higher).</summary>
    public const int MelodyLow = 52;

    /// <inheritdoc cref="MelodyLow"/>
    public const int MelodyHigh = 81;

    /// <summary>The range most of the melody should lie in: G3 to F5, the first five frets and the open strings.</summary>
    public const int PreferredLow = 55;

    /// <inheritdoc cref="PreferredLow"/>
    public const int PreferredHigh = 77;

    /// <summary>The fewest melody notes in a bar that are read as a broken chord.</summary>
    public const int ArpeggioNotes = 4;

    /// <summary>
    /// The fewest bars in a row of broken chords that are read as an accompaniment's figure: a melody that breaks its chord
    /// for a bar or two (Für Elise's bars 2–3) is still the melody.
    /// </summary>
    public const int ArpeggioRun = 3;

    /// <summary>A leap: three semitones or more.</summary>
    private const int Leap = 3;

    public static MelodyLine Melody(IReadOnlyList<Note> notes)
    {
        MotifTexture texture = MotifTexture.Read(notes);
        IReadOnlyList<Note> top = texture.Melody;
        Attribution? picked = texture.IsSingleLine ? null : Attribution.Inferred(MotifTexture.Confidence);
        int shift = BestOctave(top);
        var line = new List<GuitarNote>(top.Count);
        for (int index = 0; index < top.Count; index++)
        {
            Note note = top[index];
            Tick end = index + 1 < top.Count && top[index + 1].Span.Onset < note.Span.End ? top[index + 1].Span.Onset : note.Span.End;
            int moved = Folded(note.Pitch.MidiNumber + shift) - note.Pitch.MidiNumber;
            Note played = note with
            {
                Pitch = new Pitch(note.Pitch.MidiNumber + moved),
                Span = TickSpan.FromBounds(note.Span.Onset, end),
                Attribution = picked ?? note.Attribution,
            };
            line.Add(new GuitarNote(played, GuitarVoice.Melody, moved));
        }

        return new MelodyLine(line, shift, texture.IsSingleLine);
    }

    /// <summary>
    /// The bass: in each bar of each chord, the lowest note not in the melody struck in its first beat, held to the chord's
    /// end in the bar, in the octave from the instrument's lowest note up (nearest the written one) and below the melody it
    /// sounds with. Where nothing is struck, the bass before is held on through the chord.
    /// </summary>
    /// <param name="lowest">The lowest pitch the guitar plays: its last string open, with the capo.</param>
    public static IReadOnlyList<GuitarNote> Bass(IReadOnlyList<Note> notes, IReadOnlyList<ChordSpan> chords, MeterMap meter, IReadOnlyList<GuitarNote> melody, int lowest)
    {
        var inMelody = melody.Select(static note => note.Id).ToHashSet(StringComparer.Ordinal);
        Note[] others = [.. notes.Where(note => !inMelody.Contains(note.Id))
            .OrderBy(static note => note.Span.Onset).ThenBy(static note => note.Pitch.MidiNumber).ThenBy(static note => note.Id, StringComparer.Ordinal)];
        var bass = new List<GuitarNote>();
        foreach (ChordSpan chord in chords)
        {
            bool first = true;
            foreach (TickSpan part in InBars(chord.Span, meter))
            {
                long beat = meter.SignatureAt(part.Onset).BeatTicks;
                Note? struck = others
                    .Where(note => note.Span.Onset >= part.Onset && note.Span.Onset.Value < Math.Min(part.End.Value, part.Onset.Value + beat))
                    .OrderBy(static note => note.Pitch.MidiNumber)
                    .FirstOrDefault();
                if (struck is null)
                {
                    // Held on through the chord where nothing new is struck, while it stays under the melody.
                    if (!first && bass.Count > 0 && bass[^1].Note.Span.End == part.Onset && bass[^1].Pitch < Ceiling(melody, part))
                    {
                        bass[^1] = bass[^1] with { Note = bass[^1].Note with { Span = TickSpan.FromBounds(bass[^1].Note.Span.Onset, part.End) } };
                    }

                    first = false;
                    continue;
                }

                first = false;
                var span = TickSpan.FromBounds(struck.Span.Onset, part.End);
                if (InBassOctave(struck.Pitch.MidiNumber, lowest, Ceiling(melody, span)) is int pitch)
                {
                    Note played = struck with { Pitch = new Pitch(pitch), Span = span, Attribution = Attribution.Inferred(MotifTexture.Confidence) };
                    bass.Add(new GuitarNote(played, GuitarVoice.Bass, pitch - struck.Pitch.MidiNumber));
                }
            }
        }

        return bass;
    }

    /// <summary>
    /// The bars whose melody reads as a broken chord, in runs of at least <see cref="ArpeggioRun"/> bars: each with at least
    /// <see cref="ArpeggioNotes"/> notes, three pitch classes or more, every one a tone of the chord sounding with it, and at
    /// least half the steps between them leaps. There the top voice may be an accompaniment's figure rather than the melody
    /// (the prototype's All My Joy), which the engine says.
    /// </summary>
    public static IReadOnlyList<int> ArpeggioBars(IReadOnlyList<GuitarNote> melody, IReadOnlyList<ChordSpan> chords, MeterMap meter)
    {
        var bars = new List<int>();
        foreach (IGrouping<int, GuitarNote> bar in melody.GroupBy(note => meter.BarAt(note.Note.Span.Onset).Number))
        {
            GuitarNote[] notes = [.. bar];
            int[] moves = [.. notes.Zip(notes.Skip(1), static (a, b) => Math.Abs(b.Written - a.Written))];
            bool inChords = notes.All(note => chords.FirstOrDefault(chord => chord.Span.Contains(note.Note.Span.Onset)) is { } chord && chord.Chord.Contains(note.Pitch));
            if (notes.Length >= ArpeggioNotes && inChords && notes.Select(static note => note.Pitch % 12).Distinct().Count() >= 3
                && moves.Count(static move => move >= Leap) * 2 >= moves.Length)
            {
                bars.Add(bar.Key);
            }
        }

        return [.. Words.Runs(bars).Where(static run => run.Last - run.First + 1 >= ArpeggioRun).SelectMany(static run => Enumerable.Range(run.First, run.Last - run.First + 1))];
    }

    /// <summary>The octave the whole melody moves by: the one that puts most notes in the preferred range, then in range; the smaller move on a tie.</summary>
    private static int BestOctave(IReadOnlyList<Note> melody) =>
        Enumerable.Range(-3, 7)
            .Select(octave => (Shift: 12 * octave, Score: melody.Sum(note => Fit(note.Pitch.MidiNumber + (12 * octave)))))
            .OrderByDescending(static entry => entry.Score)
            .ThenBy(static entry => Math.Abs(entry.Shift))
            .ThenBy(static entry => entry.Shift)
            .First().Shift;

    private static int Fit(int pitch) => pitch is >= PreferredLow and <= PreferredHigh ? 2 : pitch is >= MelodyLow and <= MelodyHigh ? 1 : 0;

    /// <summary>A pitch moved by octaves into the melody's range.</summary>
    private static int Folded(int pitch)
    {
        while (pitch > MelodyHigh)
        {
            pitch -= 12;
        }

        while (pitch < MelodyLow)
        {
            pitch += 12;
        }

        return pitch;
    }

    /// <summary>
    /// The pitch in the octave from <paramref name="lowest"/> up (both ends in) nearest the written one, the lower on a tie,
    /// below <paramref name="ceiling"/>; null when no such pitch is below it.
    /// </summary>
    private static int? InBassOctave(int written, int lowest, int ceiling)
    {
        int first = lowest + ((((written - lowest) % 12) + 12) % 12);
        int[] choices = [.. new[] { first - 12, first, first + 12 }.Where(pitch => pitch >= lowest && pitch <= lowest + 12 && pitch < ceiling)];
        return choices.Length == 0 ? null : choices.OrderBy(pitch => Math.Abs(pitch - written)).ThenBy(static pitch => pitch).First();
    }

    /// <summary>The lowest melody pitch sounding in a span, or above any pitch when none sounds.</summary>
    private static int Ceiling(IReadOnlyList<GuitarNote> melody, TickSpan span) =>
        melody.Where(note => note.Note.Span.Overlaps(span)).Select(static note => note.Pitch).DefaultIfEmpty(Pitch.MaxMidiNumber + 1).Min();

    /// <summary>A span cut at the bar lines it crosses.</summary>
    private static IEnumerable<TickSpan> InBars(TickSpan span, MeterMap meter)
    {
        Tick at = span.Onset;
        while (at < span.End)
        {
            Tick end = meter.BarAt(at).Span.End < span.End ? meter.BarAt(at).Span.End : span.End;
            yield return TickSpan.FromBounds(at, end);
            at = end;
        }
    }
}