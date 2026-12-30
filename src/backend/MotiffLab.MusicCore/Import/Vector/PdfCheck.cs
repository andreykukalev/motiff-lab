namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>What the pages of a PDF say together of the notes this device reads from it.</summary>
internal enum PdfCheckKind
{
    /// <summary>Every page with music is read.</summary>
    Whole,

    /// <summary>Some pages with music are read, some are not.</summary>
    Part,

    /// <summary>No page is read: the pages are pictures.</summary>
    Scan,

    /// <summary>No page is read, though a notation program drew at least one of them.</summary>
    Unreadable,

    /// <summary>The PDF has no music: words, with pictures among them or none.</summary>
    Text,
}

/// <summary>
/// The verdict on a whole PDF, made from the readings of all its pages: the library's words beside the piece, its filter and
/// «Получить ноты» all say this one (milestone 01, #1428).
/// </summary>
/// <param name="Kind">What the pages say together.</param>
/// <param name="Read">The pages read, from 1.</param>
/// <param name="Unread">The pages with music that are not read and why; a page without music is in neither list.</param>
internal sealed record PdfCheck(PdfCheckKind Kind, IReadOnlyList<int> Read, IReadOnlyList<(int Page, VectorPageReason Reason)> Unread)
{
    /// <summary>A PDF of words with fewer pictures over a page than this share of its pages is words, not a scan.</summary>
    private const double LeastScanned = 0.25;

    public static PdfCheck Of(IReadOnlyList<VectorPageReading> pages)
    {
        int[] read = [.. pages.Where(static page => page.Kind == VectorPageKind.Read).Select(static page => page.Number)];
        (int Page, VectorPageReason Reason)[] unread = [.. pages.Where(static page => page.Reason is not null).Select(static page => (page.Number, page.Reason!.Value))];
        bool pictures = unread.All(static page => page.Reason == VectorPageReason.Image);
        if (read.Length > 0)
        {
            return new(unread.Length == 0 ? PdfCheckKind.Whole : PdfCheckKind.Part, read, unread);
        }

        return !pictures ? new(PdfCheckKind.Unreadable, read, unread)
            : unread.Length > 0 && unread.Length >= LeastScanned * pages.Count ? new(PdfCheckKind.Scan, read, unread)
            : new(PdfCheckKind.Text, [], []);
    }
}