using System.Text.RegularExpressions;

using MotiffLab.MusicCore.Events;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// What the musician says sounds in a place of a recording, by the name they gave it (brief 4.13.11, 7.1 rule 19): a chord's symbol, "Am",
/// or a note, "соль", "sol". The hints stand on it; any other name says nothing to them.
/// </summary>
/// <param name="PitchClass">The chord's root, or the note: 0 (C) to 11 (B).</param>
/// <param name="Quality">Null for a note.</param>
internal sealed partial record OwnSoundName(long StartMs, long EndMs, int PitchClass, ChordQuality? Quality)
{
    private static readonly Dictionary<string, int> s_steps = new(StringComparer.OrdinalIgnoreCase)
    {
        ["C"] = 0,
        ["D"] = 1,
        ["E"] = 2,
        ["F"] = 3,
        ["G"] = 4,
        ["A"] = 5,
        ["B"] = 6,
        ["H"] = 6,
        ["до"] = 0,
        ["ре"] = 1,
        ["ми"] = 2,
        ["фа"] = 3,
        ["соль"] = 4,
        ["ля"] = 5,
        ["си"] = 6,
        ["do"] = 0,
        ["re"] = 1,
        ["mi"] = 2,
        ["fa"] = 3,
        ["sol"] = 4,
        ["la"] = 5,
        ["si"] = 6,
    };

    private static readonly Dictionary<string, ChordQuality> s_kinds = new(StringComparer.Ordinal)
    {
        [""] = ChordQuality.Major,
        ["m"] = ChordQuality.Minor,
        ["min"] = ChordQuality.Minor,
        ["dim"] = ChordQuality.Diminished,
        ["+"] = ChordQuality.Augmented,
        ["aug"] = ChordQuality.Augmented,
        ["sus4"] = ChordQuality.Suspended4,
        ["7"] = ChordQuality.Dominant7,
        ["maj7"] = ChordQuality.Major7,
        ["m7"] = ChordQuality.Minor7,
        ["m7♭5"] = ChordQuality.HalfDiminished7,
        ["m7b5"] = ChordQuality.HalfDiminished7,
        ["dim7"] = ChordQuality.Diminished7,
    };

    /// <summary>What <paramref name="name"/> says of the place, or null for any other name.</summary>
    public static OwnSoundName? Read(long startMs, long endMs, string name)
    {
        string typed = name.Trim();
        if (Chord().Match(typed) is { Success: true } chord && s_kinds.TryGetValue(chord.Groups["kind"].Value, out ChordQuality kind))
        {
            return new OwnSoundName(startMs, endMs, Class(chord), kind);
        }

        return Note().Match(typed) is { Success: true } note ? new OwnSoundName(startMs, endMs, Class(note), null) : null;
    }

    public bool Holds(long moment) => moment >= StartMs && moment < EndMs;

    private static int Class(Match match) => new SpelledName(s_steps[match.Groups["step"].Value], match.Groups["sign"].Value.ToUpperInvariant() switch
    {
        "" => 0,
        "#" or "♯" or "ДИЕЗ" => 1,
        _ => -1,
    }).PitchClass;

    /// <summary>"Am", "F#m7", "B♭", "E/G♯": the root a capital letter, as chords are written; the bass after a slash is not read.</summary>
    [GeneratedRegex("^(?<step>[A-H])(?<sign>[#♯b♭]?)(?<kind>[^/]*)(/[A-H][#♯b♭]?)?$", RegexOptions.CultureInvariant)]
    private static partial Regex Chord();

    /// <summary>"соль", "фа♯", "си-бемоль", "sol".</summary>
    [GeneratedRegex("^(?<step>до|ре|ми|фа|соль|ля|си|do|re|mi|fa|sol|la|si)[- ]?(?<sign>#|♯|♭|b|диез|бемоль)?$", RegexOptions.CultureInvariant | RegexOptions.IgnoreCase)]
    private static partial Regex Note();
}