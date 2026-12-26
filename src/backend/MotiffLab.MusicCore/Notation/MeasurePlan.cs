using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Notation;

/// <summary>A bar as written: its key, each part's staves laid out in it, and its metronome marks.</summary>
internal sealed record MeasurePlan(Bar Bar, int Fifths, PartMeasure[] Parts)
{
    /// <summary>The metronome marks in the bar (version 0.5.4).</summary>
    public TempoMark[] Tempos { get; init; } = [];

    /// <summary>The MEI number of the original's top staff, which the marks stand over.</summary>
    public int TempoStaff { get; init; } = 1;

    /// <summary>The chord names written over the top staff in the bar (<see cref="FrettedNotation"/>).</summary>
    public ChordSymbol[] Symbols { get; init; } = [];

    /// <summary>Whether the bar begins a line the piece keeps (<see cref="Pieces.ScoreLines"/>); never the first bar written.</summary>
    public bool StartsLine { get; init; }

    /// <summary>With <see cref="StartsLine"/>, whether it begins a page too.</summary>
    public bool StartsPage { get; init; }

    /// <summary>A repeat sign at the bar's left bar line (<see cref="RepeatSigns"/>).</summary>
    public bool RepeatStart { get; init; }

    /// <summary>A repeat sign at the bar's right bar line.</summary>
    public bool RepeatEnd { get; init; }

    /// <summary>The bar's right bar line where it is a double or a final one; null for a single one.</summary>
    public BarLine? EndLine { get; init; }

    /// <summary>The bracket of an ending over the bar; equal over all the bars under it.</summary>
    public EndingBracket? Ending { get; init; }
}

/// <summary>One part's staves in a bar, with the marks of the playing that start there.</summary>
/// <param name="FirstStaff">The MEI number of the part's top staff; the others follow it.</param>
internal sealed record PartMeasure(int FirstStaff, StaffMeasure[] Staves)
{
    /// <summary>A dynamic written under the top staff, at an onset in the bar.</summary>
    public (long At, string Level)? Dynamic { get; init; }

    /// <summary>A tempo word written over the top staff at the bar's start.</summary>
    public string? TempoWord { get; init; }

    /// <summary>Hairpins, slurs and pedal marks that start in the bar.</summary>
    public ControlEvents Controls { get; init; } = new();
}

/// <summary>One staff in a bar: a layer of elements for each voice, empty where the voice has no note.</summary>
internal sealed record StaffMeasure(List<List<Element>> Layers)
{
    /// <summary>For a tablature staff, the strings and frets its notes are played at (<see cref="StaffPlan.Tab"/>).</summary>
    public FrettedNotation? Tab { get; init; }

    /// <summary>The clefs printed in the bar, in order: one at the start of the next bar stands before the bar line, at the end of this one.</summary>
    public MusicXmlClef[] Clefs { get; init; } = [];

    /// <summary>The hand a piano staff is for (<see cref="StaffPlan.Hand"/>), none for a staff of its own track.</summary>
    public Hand? Hand { get; init; }
}