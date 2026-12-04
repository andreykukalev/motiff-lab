using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Guitar;

/// <summary>The guitar version written out (decision record 0038): its notes and/or tablature, with the chord names at «Мелодия и аккорды».</summary>
internal sealed partial record GuitarVersion
{
    /// <summary>
    /// The version as notation: the notes it plays, on a staff in the treble clef an octave down and/or as tablature at the
    /// strings and frets chosen, with the chord names over the top staff as the hand holds them under the capo.
    /// </summary>
    /// <param name="keys">The piece's key signatures.</param>
    /// <param name="end">The end of the piece.</param>
    /// <param name="bars">The bars to write, for an excerpt; the whole piece when null.</param>
    /// <param name="spelling">For notes moved to another key (version 1.10): written as the piece's notes were (<see cref="TransposedSpelling"/>).</param>
    public GeneratedNotation Notation(MeterMap meter, IEnumerable<KeyChange> keys, Tick end, GuitarDisplay display, string? title = null, BarRange? bars = null, TransposedSpelling? spelling = null)
    {
        ArgumentNullException.ThrowIfNull(meter);
        var fretted = new FrettedNotation(
            display != GuitarDisplay.Tab,
            display != GuitarDisplay.Notes,
            Notes.ToDictionary(static note => note.Note.Id, static note => new TabPlace(note.Position.String, note.Position.Fret), StringComparer.Ordinal),
            [.. Chords.Select(chord => new ChordSymbol(chord.Span.Onset, chord.Played.Symbol(PlayedKey)))]);
        return NotationGenerator.Generate(Notes.Select(static note => note.Note), meter, keys, end, title, bars: bars, spelling: spelling, fretted: fretted);
    }
}