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
    /// <param name="fingering">
    /// The left hand's fingers to write (version 1.10, <see cref="Fingering"/>), the app's (suggested), over the melody and
    /// under the bass: on the staff every note's, 0 for an open string (the spec); in the tablature each fretted note's
    /// (an open string's 0 is its fret there). None when null.
    /// </param>
    /// <param name="repeats">The piece's repeat signs, endings and double and final bar lines; none when null.</param>
    public GeneratedNotation Notation(MeterMap meter, IEnumerable<KeyChange> keys, Tick end, GuitarDisplay display, string? title = null, BarRange? bars = null, TransposedSpelling? spelling = null, GuitarFingering? fingering = null, RepeatSigns? repeats = null)
    {
        ArgumentNullException.ThrowIfNull(meter);
        var fretted = new FrettedNotation(
            display != GuitarDisplay.Tab,
            display != GuitarDisplay.Notes,
            Notes.ToDictionary(static note => note.Note.Id, static note => new TabPlace(note.Position.String, note.Position.Fret), StringComparer.Ordinal),
            [.. Chords.Select(chord => new ChordSymbol(chord.Span.Onset, chord.Played.Symbol(PlayedKey)))]);
        Dictionary<string, WrittenFinger>? fingers = fingering is null ? null : Notes
            .ToDictionary(static note => note.Note.Id, note => new WrittenFinger(fingering.Fingers[note.Note.Id], Suggested: true, Below: note.Line.Voice == GuitarVoice.Bass), StringComparer.Ordinal);
        return NotationGenerator.Generate(Notes.Select(static note => note.Note), meter, keys, end, title, bars: bars, spelling: spelling, fretted: fretted, fingers: fingers, repeats: repeats);
    }
}