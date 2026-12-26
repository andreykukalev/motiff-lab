using System.Globalization;

namespace MotiffLab.MusicCore.Notation;

/// <summary>The score's voices in order: numbered ones by number, then the others, then voices for notes added.</summary>
internal sealed class PrintedVoiceOrder : IComparer<string>
{
    public static readonly PrintedVoiceOrder Instance = new();

    public int Compare(string? x, string? y)
    {
        static (int, long, string) Key(string? voice) =>
            long.TryParse(voice, NumberStyles.None, CultureInfo.InvariantCulture, out long number) ? (0, number, string.Empty)
            : voice?.StartsWith('+') == true ? (2, 0, voice) : (1, 0, voice ?? string.Empty);
        (int, long, string) a = Key(x);
        (int, long, string) b = Key(y);
        return a.Item1 != b.Item1 ? a.Item1.CompareTo(b.Item1) : a.Item2 != b.Item2 ? a.Item2.CompareTo(b.Item2) : string.CompareOrdinal(a.Item3, b.Item3);
    }
}