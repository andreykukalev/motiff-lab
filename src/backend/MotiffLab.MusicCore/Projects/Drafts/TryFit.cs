using System.Globalization;

using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>
/// Whether a try would stand in the piece in the place of what is written (brief 4.10.24; instruction of 29 December, part
/// 3, «Подходит ли проба пьесе»): only with the same bars in the same meter, incomplete ones too. What is changed inside
/// the bars, the octave and the key do not matter.
/// </summary>
internal static class TryFit
{
    /// <summary>The most stretches of one meter a size names; past them it says only that the meters differ.</summary>
    private const int MostMeters = 3;

    public static bool SameBars(SourceMusic one, SourceMusic other) => one.Bars.SequenceEqual(other.Bars);

    /// <summary>
    /// The bars and meter on the card of the row <paramref name="music"/> beside what is <paramref name="written"/>: «8 ×
    /// 3/8», a bar cut short counted by its signature, as Für Elise's eighth is, a pickup by its own length, «1/8 + 8 × 3/8».
    /// Where that would read the same for other bars, each incomplete one is named too: «7 × 3/8 + 2/8».
    /// </summary>
    public static string Size(SourceMusic written, SourceMusic music, Words words)
    {
        string size = Size(music, words, exact: false);
        return !SameBars(written, music) && size == Size(written, words, exact: false) ? Size(music, words, exact: true) : size;
    }

    /// <summary>The runs of bars of one signature; past <see cref="MostMeters"/> of them «12 тактов, размеры разные».</summary>
    private static string Size(SourceMusic music, Words words, bool exact)
    {
        List<(TimeSignature Signature, bool Alone, int Count)> runs = [];
        for (int index = 0; index < music.Bars.Count; index++)
        {
            AssemblyBar bar = music.Bars[index];
            bool alone = (bar.IsShort || bar.IsLong) && (exact || (index == 0 && music.HasPickup));
            TimeSignature signature = alone ? TimeSignature.OfLength(bar.Span.Duration, bar.Signature) : bar.Signature;
            if (runs.Count > 0 && !alone && runs[^1] is { Alone: false } run && run.Signature == signature)
            {
                runs[^1] = run with { Count = run.Count + 1 };
            }
            else
            {
                runs.Add((signature, alone, 1));
            }
        }

        return runs.Count > MostMeters
            ? words.T($"{music.Bars.Count} bars, meters differ", $"{words.Count(music.Bars.Count, "", "", "такт", "такта", "тактов")}, размеры разные")
            : string.Join(" + ", runs.Select(static run => run.Alone ? run.Signature.ToString() : string.Create(CultureInfo.InvariantCulture, $"{run.Count} × {run.Signature}")));
    }

    /// <summary>
    /// Where the place <paramref name="written"/> was copied from is in the piece's notes as they are now
    /// (<paramref name="piece"/>, the Notes <paramref name="notes"/>), and null for the reason; else why nothing of the draft
    /// can stand there: it was copied from other notes, or the bars there are others now.
    /// </summary>
    public static (TickSpan? Span, string? Reason) InPiece(DraftVariant written, SourceMusic piece, string notes, Words words)
    {
        TickSpan span = written.From.Span;
        if (written.From.Project is not null || written.From.Notes != notes || written.Provenance.Op == NotesProvenance.Variation)
        {
            return (null, words.T(
                "This place was not taken from the piece's notes. It is heard and played in the draft; it will not stand in the piece.",
                "Это место взято не из нот пьесы. Его слушают и играют в черновике, в пьесу оно не встанет."));
        }

        bool there = span.End <= piece.End && AssemblyBars.Moved(AssemblyBars.Cut(piece.Bars, span.Onset, span.End), -span.Onset.Value).SequenceEqual(written.Music.Bars);
        return there ? (span, null) : (null, words.T(
            "The piece's bars here are not what they were when this place was taken. It is heard and played in the draft; it will not stand in the piece.",
            "Такты пьесы здесь уже не те, что были, когда место взяли в черновик. Его слушают и играют в черновике, в пьесу оно не встанет."));
    }

    /// <summary>Why a try of other bars does not stand in the place of <paramref name="written"/>, in one phrase (B-38); null when it does.</summary>
    public static string? Reason(SourceMusic written, SourceMusic music, Words words)
    {
        if (SameBars(written, music))
        {
            return null;
        }

        string here = Size(music, written, words);
        return words.T(
            $"The piece has {here} here. This try is heard and played in the draft; it will not stand in the piece.",
            $"В пьесе здесь {here}. Эту пробу слушают и играют в черновике, в пьесу она не встанет.");
    }
}