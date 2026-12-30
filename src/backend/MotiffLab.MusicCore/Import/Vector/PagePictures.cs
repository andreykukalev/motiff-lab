using UglyToad.PdfPig.Content;
using UglyToad.PdfPig.Core;

namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>The pictures a page of a PDF holds: a scan is one over the page, or strips of one; a logo or a figure covers little.</summary>
internal static class PagePictures
{
    /// <summary>The share of the page they cover, 0 to 1, each by the upright box round it (one may be turned or mirrored) as far as it is on the page.</summary>
    public static double Share(Page page)
    {
        double covered = 0;
        foreach (IPdfImage image in page.GetImages())
        {
            PdfRectangle box = image.BoundingBox;
            PdfPoint[] corners = [box.TopLeft, box.TopRight, box.BottomLeft, box.BottomRight];
            double width = Math.Min(corners.Max(static corner => corner.X), page.Width) - Math.Max(corners.Min(static corner => corner.X), 0);
            double height = Math.Min(corners.Max(static corner => corner.Y), page.Height) - Math.Max(corners.Min(static corner => corner.Y), 0);
            covered += Math.Max(0, width) * Math.Max(0, height);
        }

        return Math.Min(1, covered / (page.Width * page.Height));
    }
}