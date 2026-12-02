using MotiffLab.MusicCore.Guitar;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>A note of a guitar draft, by its id in the draft, at the string and fret the engine chose for it.</summary>
internal sealed record GuitarPlace(string Note, FretPosition Position)
{
    public string Note { get; } = !string.IsNullOrWhiteSpace(Note) ? Note : throw new ArgumentException("A place on the fretboard names its note.", nameof(Note));
}

/// <summary>
/// The guitar of a guitar draft (decision record 0038, section 8; project file 21): the instrument (its tuning and frets),
/// the capo the version was made with and whether the engine chose it, the level and fingering asked for, and each note's
/// place on the fretboard as the engine chose it when the draft was made. The engine's later rules never move these; the
/// player's «другая струна» are the draft's steps (<see cref="DraftString"/>).
/// </summary>
/// <param name="CapoChosen">True when the engine chose the capo («авто»), false when the player asked for it.</param>
internal sealed record DraftGuitar(GuitarInstrument Instrument, int Capo, bool CapoChosen, GuitarLevel Level, FingeringStrategy Strategy, IReadOnlyList<GuitarPlace> Positions)
{
    public GuitarInstrument Instrument { get; } = Instrument is { Strings.Count: > 0, Frets: > 0 } && Instrument.Strings.All(static pitch => pitch is >= 0 and <= 127)
        ? Instrument
        : throw new ArgumentException("A guitar has strings of MIDI pitches and frets.", nameof(Instrument));

    public int Capo { get; } = Capo is >= 0 and <= GuitarInstrument.MaxCapo ? Capo : throw new ArgumentOutOfRangeException(nameof(Capo), Capo, $"The capo is on a fret from 0 to {GuitarInstrument.MaxCapo}.");

    public IReadOnlyList<GuitarPlace> Positions { get; } = Positions.Select(static place => place.Note).Distinct(StringComparer.Ordinal).Count() == Positions.Count
        && Positions.All(place => place.Position.String >= 1 && place.Position.String <= Instrument.Strings.Count && place.Position.Fret >= 0 && place.Position.Fret <= Instrument.Frets - Capo)
        ? [.. Positions]
        : throw new ArgumentException("Each note has one place, on a string of the guitar and a fret it has above the capo.", nameof(Positions));

    /// <summary>What the guitar version is asked for again: the capo chosen again by the engine where it chose it before.</summary>
    public GuitarRequest Request => new(Level, CapoChosen ? null : Capo, Strategy);
}
