using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Tests.Notation;

namespace MotiffLab.MusicCore.Tests.Guitar;

/// <summary>The pieces the guitar engine's tests play: Für Elise from the app's example, and notes written here.</summary>
internal static class GuitarFixtures
{
    public const long Quarter = 480;

    public const long Whole = 4 * Quarter;

    private static readonly Lazy<ImportedPiece> s_furElise = new(() =>
        PieceImporter.Import("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml"))).Piece!);

    public static ImportedPiece FurElise => s_furElise.Value;

    public static MusicalKey FurEliseKey => PieceDna.OpeningKey(FurElise.Notes, FurElise.Meter, FurElise.Keys, FurElise.End)!.Key;

    /// <summary>A note of track 0, as the notation writer's tests build it.</summary>
    public static Note N(string id, int pitch, long onset, long duration, Hand? hand = null) => NotationParts.Note(id, pitch, onset, duration, hand: hand);

    /// <summary>
    /// A bar a chord in 4/4: the left hand holds the chord's <paramref name="low"/> pitches a whole bar, the right hand plays
    /// <paramref name="high"/> as notes of an equal length that fill the bar.
    /// </summary>
    public static IEnumerable<Note> Bars(params (int[] Low, int[] High)[] bars) =>
        bars.SelectMany((bar, index) =>
            bar.Low.Select((pitch, at) => N($"l{index}_{at}", pitch, index * Whole, Whole, Hand.Left))
                .Concat(bar.High.Select((pitch, at) => N($"r{index}_{at}", pitch, (index * Whole) + (at * Whole / bar.High.Length), Whole / bar.High.Length, Hand.Right))));
}