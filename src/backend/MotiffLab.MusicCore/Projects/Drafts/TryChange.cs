using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// What is asked of a try, by the musician's tap or the assistant's proposal: only what is set here changes, the rest of
/// its recipe stays. Its name apart, which the assistant never gives.
/// </summary>
internal sealed record TryChange
{
    /// <summary>Every change taken back first, to the row <see cref="DraftPlace.Base"/> names.</summary>
    public bool Written { get; init; }

    /// <summary>The accompaniment's pattern; its chords stay, or are the place's for a try that had none.</summary>
    public AccompanimentStyle? Style { get; init; }

    /// <summary>Chords by the index of their bar, over those the accompaniment has, as they sound in the try.</summary>
    public IReadOnlyList<(int Bar, AccompanimentChord Chord)> Chords { get; init; } = [];

    public TryPattern? Pattern { get; init; }

    /// <summary><see cref="TryRhythm.OtherMeter"/> with <see cref="Meter"/>, the others without.</summary>
    public TryRhythm? Rhythm { get; init; }

    public TimeSignature? Meter { get; init; }

    public bool? RhythmOnly { get; init; }

    public bool? Ornaments { get; init; }

    public int? Octave { get; init; }

    public int? Semitones { get; init; }

    /// <summary>The recipe with the change.</summary>
    /// <param name="place">The place's chords, read only when an accompaniment is put (<see cref="PlaceChords"/>).</param>
    /// <exception cref="ArgumentException">A chord for a try that is no accompaniment, or for a bar it has not.</exception>
    public TryRecipe On(TryRecipe recipe, string written, MusicalKey key, Func<IReadOnlyList<AccompanimentChord>> place)
    {
        ArgumentNullException.ThrowIfNull(recipe);
        ArgumentNullException.ThrowIfNull(place);
        TryRecipe start = Written ? new TryRecipe(written) { Name = recipe.Name } : recipe;
        TryRecipe changed = start with
        {
            Pattern = Pattern ?? start.Pattern,
            Rhythm = Rhythm ?? start.Rhythm,
            Meter = Rhythm is null ? start.Meter : Meter,
            RhythmOnly = RhythmOnly ?? start.RhythmOnly,
            Ornaments = Ornaments ?? start.Ornaments,
            Octave = Octave ?? start.Octave,
            Semitones = Semitones ?? start.Semitones,
        };
        return changed with { Accompaniment = Accompanied(start.Accompaniment, changed.Semitones, key, place) };
    }

    /// <summary>The accompaniment with the pattern and the bars' chords of this change; the chords are named as the moved try sounds.</summary>
    private TryAccompaniment? Accompanied(TryAccompaniment? held, int semitones, MusicalKey key, Func<IReadOnlyList<AccompanimentChord>> place)
    {
        TryAccompaniment? built = Style is { } style ? new TryAccompaniment(style, held?.Chords ?? place()) : held;
        foreach ((int bar, AccompanimentChord chord) in Chords)
        {
            built = bar >= 0 && bar < built?.Chords.Count ? built.With(bar, chord.Moved(-semitones, key)) : throw new ArgumentException($"The try has no accompaniment with a bar {bar}.");
        }

        return built;
    }

    /// <summary>What is set, as drafts.try takes it.</summary>
    public void Write(Utf8JsonWriter json)
    {
        ArgumentNullException.ThrowIfNull(json);
        Flag(json, "written", Written ? true : null);
        Text(json, "accompaniment", Style is { } style ? JsonWrite.Name(style) : null);
        if (Chords.Count > 0)
        {
            json.WriteStartArray("chords");
            foreach ((int bar, AccompanimentChord chord) in Chords)
            {
                json.WriteStartObject();
                json.WriteNumber("bar", bar);
                chord.WriteFields(json);
                json.WriteEndObject();
            }

            json.WriteEndArray();
        }

        Text(json, "pattern", Pattern is { } pattern ? JsonWrite.Name(pattern) : null);
        Text(json, "rhythm", Rhythm is { } rhythm ? JsonWrite.Name(rhythm) : null);
        if (Meter is { } meter)
        {
            JsonWrite.Numbers(json, "meter", [meter.Numerator, meter.Denominator]);
        }

        Flag(json, "rhythmOnly", RhythmOnly);
        Flag(json, "ornaments", Ornaments);
        Number(json, "octave", Octave);
        Number(json, "semitones", Semitones);
    }

    private static void Text(Utf8JsonWriter json, string name, string? value)
    {
        if (value is not null)
        {
            json.WriteString(name, value);
        }
    }

    private static void Flag(Utf8JsonWriter json, string name, bool? value)
    {
        if (value is { } flag)
        {
            json.WriteBoolean(name, flag);
        }
    }

    private static void Number(Utf8JsonWriter json, string name, int? value)
    {
        if (value is { } number)
        {
            json.WriteNumber(name, number);
        }
    }
}