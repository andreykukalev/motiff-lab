using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Guitar;

/// <summary>A note as the guitar version plays it: its line, its place on the fretboard and the other places it could take there.</summary>
internal sealed record FrettedNote(GuitarNote Line, FretPosition Position, IReadOnlyList<FretPosition> Alternatives)
{
    public Note Note => Line.Note;
}

/// <summary>What the guitar version did, counted for its facts and the answer.</summary>
/// <param name="BassUp">Bass notes played an octave higher, where they would not fit the hand with the melody.</param>
/// <param name="BassLeftOut">Bass notes left out, where neither octave fits the hand with the melody.</param>
/// <param name="BassCut">Bass notes let go before their end, where the next melody note could not be played with them.</param>
/// <param name="HighestFret">The highest fret played, from the capo; 0 with no notes.</param>
/// <param name="HighestAt">The note played at the highest fret first; null with no notes.</param>
/// <param name="HardBars">Bars with a stretch of <see cref="Fretboard.MaxStretch"/> frets or a jump of the hand over four frets within a beat.</param>
/// <param name="ArpeggioBars">Bars whose top voice reads as a broken chord (<see cref="GuitarLines.ArpeggioBars"/>).</param>
internal sealed record GuitarCounts(int BassUp, int BassLeftOut, int BassCut, int HighestFret, FrettedNote? HighestAt, IReadOnlyList<int> HardBars, IReadOnlyList<int> ArpeggioBars);

/// <summary>
/// The guitar version of a piece (decision record 0038): a view worked out from the piece's notes, never saved. The melody
/// (<see cref="GuitarLines"/>), at «Мелодия и бас» the bass, at «Мелодия и аккорды» the chords and their shapes
/// (<see cref="GuitarChords"/>) under the capo chosen (<see cref="ChordShapes.BestCapo"/>) or asked for, each note laid on
/// the fretboard (<see cref="Fretboard"/>) with the other places it could take, and the facts of what was done. Everything
/// the engine chose is inferred: the melody of chords, the bass, the chords, every position. Pure: the same notes, meter,
/// key and request give the same version.
/// </summary>
internal sealed partial record GuitarVersion(
    GuitarRequest Request,
    GuitarInstrument Instrument,
    int Capo,
    MusicalKey Key,
    MelodyLine Melody,
    IReadOnlyList<GuitarNote> Bass,
    IReadOnlyList<FrettedNote> Notes,
    IReadOnlyList<GuitarChord> Chords,
    GuitarCounts Counts)
{
    /// <summary>The confidence of a melody note in a bar that reads as a broken chord: the top voice there may not be the melody.</summary>
    public const double ArpeggioConfidence = 0.5;

    /// <summary>
    /// The left hand's fingers of the notes as they are laid (version 1.10, <see cref="GuitarFingering"/>), worked out
    /// each time from <see cref="Notes"/>: the engine's places, or a guitar draft's.
    /// </summary>
    public GuitarFingering Fingering() => GuitarFingering.Of(Notes);

    /// <summary>The key the chord shapes are spelled in: the piece's, as many semitones lower as the capo raises.</summary>
    public MusicalKey PlayedKey => MusicalKey.OnTonic(Key.TonicPitchClass - Capo + 12, Key.Mode);

    /// <summary>
    /// The guitar version of the notes in the key they open in (<see cref="PieceDna.OpeningKey"/>, C major when none is
    /// found), on the standard guitar unless another <paramref name="instrument"/> is given: <c>guitar.view</c>'s and a
    /// guitar draft's.
    /// </summary>
    /// <param name="keys">The key signatures the notes' source states.</param>
    /// <param name="end">Where the notes' music ends.</param>
    public static GuitarVersion Of(IReadOnlyList<Note> notes, MeterMap meter, IReadOnlyList<KeySignature> keys, Tick end, GuitarRequest request, GuitarInstrument? instrument = null) =>
        Of(notes, meter, PieceDna.OpeningKey(notes, meter, keys, end)?.Key ?? MusicalKey.CMajor, request, instrument);

    /// <summary>The guitar version of the notes, on the standard guitar unless another <paramref name="instrument"/> is given.</summary>
    /// <param name="key">The piece's key: it spells the chords and tips the harmony finder's near ties.</param>
    public static GuitarVersion Of(IReadOnlyList<Note> notes, MeterMap meter, MusicalKey key, GuitarRequest request, GuitarInstrument? instrument = null)
    {
        ArgumentNullException.ThrowIfNull(notes);
        ArgumentNullException.ThrowIfNull(meter);
        ArgumentNullException.ThrowIfNull(request);
        GuitarInstrument guitar = instrument ?? GuitarInstrument.Standard;
        MelodyLine melody = GuitarLines.Melody(notes);
        IReadOnlyList<ChordSpan> found = notes.Count == 0
            ? []
            : HarmonyAnalyzer.FindChords(notes, meter, TickSpan.FromBounds(notes.Min(static note => note.Span.Onset), notes.Max(static note => note.Span.End)), key);
        IReadOnlyList<ChordSpan> paced = GuitarChords.AtLeadSheetPace(found, meter);
        int capo = request.Capo ?? (request.Level == GuitarLevel.MelodyAndChords ? ChordShapes.BestCapo(paced) : 0);
        IReadOnlyList<int> arpeggios = GuitarLines.ArpeggioBars(melody.Notes, found, meter);
        melody = melody with
        {
            Notes = [.. melody.Notes.Select(note => arpeggios.Contains(meter.BarAt(note.Note.Span.Onset).Number) && !melody.SingleLine
            ? note with { Note = note.Note with { Attribution = Attribution.Inferred(ArpeggioConfidence) } }
            : note)]
        };
        IReadOnlyList<GuitarNote> bass = request.Level == GuitarLevel.MelodyAndBass ? GuitarLines.Bass(notes, paced, meter, melody.Notes, guitar.Lowest(capo)) : [];
        IReadOnlyList<FretGroup> groups = Fretboard.Groups([.. melody.Notes, .. bass], guitar.Lowest(capo));
        IReadOnlyList<FretChoice> path = Fretboard.Lay(groups, guitar, capo, request.Strategy);
        (FrettedNote[] placed, int cut) = Placed(groups, path, guitar, capo);
        IReadOnlyList<GuitarChord> chords = request.Level == GuitarLevel.MelodyAndChords ? GuitarChords.Of(paced, notes, capo) : [];
        FrettedNote? highest = placed.Length == 0 ? null : placed.MaxBy(static note => note.Position.Fret);
        var counts = new GuitarCounts(
            placed.Count(note => note.Line.Voice == GuitarVoice.Bass && bass.First(line => line.Id == note.Line.Id).Pitch != note.Line.Pitch),
            bass.Count(line => !placed.Any(note => note.Line.Id == line.Id)),
            cut,
            highest?.Position.Fret ?? 0,
            highest,
            HardBars([.. groups.Select((group, index) => (group.At, path[index].Positions))], meter),
            arpeggios);
        return new GuitarVersion(request, guitar, capo, key, melody, bass, placed, chords, counts);
    }

    /// <summary>
    /// Each note once, where it is struck, with the other places it could take there; a held note the path lets go ends at
    /// the first onset where the hand cannot hold it with what is played. In time order, the melody before the bass.
    /// Returns the notes and how many were let go.
    /// </summary>
    private static (FrettedNote[] Notes, int Cut) Placed(IReadOnlyList<FretGroup> groups, IReadOnlyList<FretChoice> path, GuitarInstrument instrument, int capo)
    {
        var placed = new Dictionary<string, FrettedNote>(StringComparer.Ordinal);
        var cuts = new Dictionary<string, Tick>(StringComparer.Ordinal);
        for (int index = 0; index < path.Count; index++)
        {
            IReadOnlyList<GuitarNote> sounding = path[index].Option.Sounding;
            for (int at = 0; at < sounding.Count; at++)
            {
                placed.TryAdd(sounding[at].Id, new FrettedNote(sounding[at], path[index].Positions[at], Fretboard.Alternatives(path[index], at, instrument, capo)));
            }

            // A note the path lets go rings on while the hand can hold it with what is played; it is cut only where it cannot.
            foreach (string held in groups[index].Held.Where(id => placed.ContainsKey(id) && !cuts.ContainsKey(id) && !sounding.Any(note => note.Id == id)))
            {
                FrettedNote note = placed[held];
                if (!Fretboard.Playable([.. sounding, note.Line], [.. path[index].Positions, note.Position]))
                {
                    cuts[held] = groups[index].At;
                }
            }
        }

        FrettedNote[] notes = [.. placed.Values
            .Select(note => cuts.TryGetValue(note.Line.Id, out Tick end)
                ? note with { Line = note.Line with { Note = note.Note with { Span = TickSpan.FromBounds(note.Note.Span.Onset, end) } } }
                : note)
            .OrderBy(static note => note.Note.Span.Onset)
            .ThenBy(static note => note.Line.Voice)];
        return (notes, cuts.Count);
    }

    /// <summary>
    /// The bars where the hand stretches <see cref="Fretboard.MaxStretch"/> frets, or jumps over four frets from where it last
    /// was to a note less than a beat after the last: each onset in time order with the positions of the notes sounding there.
    /// </summary>
    private static IReadOnlyList<int> HardBars(IReadOnlyList<(Tick At, IReadOnlyList<FretPosition> Positions)> onsets, MeterMap meter)
    {
        var bars = new SortedSet<int>();
        (int Low, int High)? hand = null;
        for (int index = 0; index < onsets.Count; index++)
        {
            Bar bar = meter.BarAt(onsets[index].At);
            (int Low, int High)? now = Fretboard.HandOf(onsets[index].Positions);
            bool stretch = Fretboard.StretchOf(onsets[index].Positions) >= Fretboard.MaxStretch;
            bool jump = index > 0 && Fretboard.Shift(hand, now) > 4
                && onsets[index].At.Value - onsets[index - 1].At.Value < bar.Signature.BeatTicks;
            hand = now ?? hand;
            if (stretch || jump)
            {
                bars.Add(bar.Number);
            }
        }

        return [.. bars];
    }
}