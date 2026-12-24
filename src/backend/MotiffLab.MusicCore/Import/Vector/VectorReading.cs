using UglyToad.PdfPig.Content;

using PigDocument = UglyToad.PdfPig.PdfDocument;

namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// A PDF read page by page (milestone 01, #1133), each page as <see cref="VectorReader.Read"/> reads it: the key, clefs and
/// meter in force go from a page to the next, so the pages are read in their order. The PDF is opened anew for each page and
/// nothing of it is held between them.
/// </summary>
internal sealed class VectorReading
{
    private ReadingState state = new();

    /// <summary>The last page asked for, from 1; 0 before the first.</summary>
    private int last;

    /// <summary>
    /// The page <paramref name="number"/> of the PDF and how many it has. Page 1 begins the reading anew; any other must be
    /// the one after the last asked for, which counts as asked for even when it could not be read.
    /// </summary>
    /// <exception cref="ArgumentException">The bytes are not a PDF the reader can open, there is no such page, or it is not the next one.</exception>
    public (VectorPageReading Page, int Pages) Read(byte[] pdf, int number)
    {
        ArgumentNullException.ThrowIfNull(pdf);
        if (number != 1 && number != last + 1)
        {
            throw new ArgumentException($"The pages are read in their order: page 1 or {last + 1}, not {number}.", nameof(number));
        }

        using PigDocument document = VectorReader.Open(pdf);
        if (number > document.NumberOfPages)
        {
            throw new ArgumentException($"The PDF has {document.NumberOfPages} pages.", nameof(number));
        }

        if (number == 1)
        {
            state = new ReadingState();
        }

        last = number;
        Page page = document.GetPage(number);
        return (VectorReader.ReadPage(VectorPage.Read(document, page), state), document.NumberOfPages);
    }
}