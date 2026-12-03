using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Notation;

/// <summary>Where a note is played on a fretted instrument: its course (string 1 the highest) and its fret.</summary>
internal readonly record struct TabPlace(int Course, int Fret);

/// <summary>A chord name written over the top staff at an onset, as inferred (<c>harm type="inferred"</c>).</summary>
internal sealed record ChordSymbol(Tick At, string Text);

/// <summary>
/// A piece written for the guitar (decision record 0038): one line of notes on a staff of its own, in the treble clef an
/// octave down, and/or as tablature, with chord names over the top staff. The tablature writes each note's fret on its
/// string from <see cref="Places"/>; a tied note's later pieces, and rests, are spaces there. It draws the note values
/// (<c>tabDurSym</c>) only when it stands alone: under the staff of notes the rhythm is read from the notes.
/// </summary>
/// <param name="Notes">True for the staff of notes.</param>
/// <param name="Tab">True for the tablature.</param>
/// <param name="Places">Each note's string and fret, by note id; a note without one is a space in the tablature.</param>
/// <param name="Symbols">The chord names, at their onsets.</param>
internal sealed record FrettedNotation(bool Notes, bool Tab, IReadOnlyDictionary<string, TabPlace> Places, IReadOnlyList<ChordSymbol> Symbols)
{
    /// <summary>
    /// The prefix of a note's id in the tablature: the note is written twice, on the staff and in the tablature. A group
    /// struck together takes "tab-c_" and its first note's id, so no two elements share an id.
    /// </summary>
    public const string TabIdPrefix = "tab-";

    /// <summary>True when the tablature draws the note values: when there is no staff of notes above it.</summary>
    public bool DurationSymbols => !Notes;

    /// <summary>The staves, numbered from <paramref name="firstStaff"/> down: the notes', then the tablature, each with every note.</summary>
    public List<StaffPlan> Staves(ShownNote[] notes, int firstStaff)
    {
        var staves = new List<StaffPlan>();
        if (Notes)
        {
            staves.Add(new StaffPlan(firstStaff, 0, Clef.Treble8, null, false, notes));
        }

        if (Tab)
        {
            staves.Add(new StaffPlan(firstStaff + staves.Count, 0, Clef.Tab, null, false, notes) { Tab = this });
        }

        return staves;
    }
}