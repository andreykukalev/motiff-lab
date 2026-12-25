using System.Text;
using System.Xml.Linq;

namespace MotiffLab.MusicCore.Import.Scan;

/// <summary>The score of a page merged by <see cref="ScanMerge"/> as it leaves it: laid out as the paper is, and saying how it was read.</summary>
internal static class ScanMergedScore
{
    /// <summary>The bytes of the score.</summary>
    /// <param name="root">The page's merged score.</param>
    /// <param name="engines">The engines whose readings were merged.</param>
    /// <param name="bars">Its bars as they were voted.</param>
    /// <param name="evidence">What was found on the page; null when the merge had none to settle by.</param>
    /// <param name="barOf">The bar of the evidence each measure of the score is, by index.</param>
    public static byte[] Finished(XElement root, string[] engines, IReadOnlyList<ScanMergedBar> bars, ScanEvidence? evidence, Func<int, int?> barOf)
    {
        if (evidence is not null)
        {
            ScanPaper.Mark(root, evidence, barOf);
        }

        int again = bars.Count(static bar => bar.ReadAgain);
        ScanRepair.Say(root, $"Motiff Lab scan merge: each staff of each bar from the reading most of {string.Join(", ", engines)} agree on; "
            + (evidence is null ? "" : "without agreement, the reading the page's symbols agree with; ")
            + (again > 0 ? $"{again} bars the player marked as read badly from another reading than before; " : "")
            + $"{bars.Count(static bar => bar.Level == ScanLevel.Check)} of {bars.Count} bars to check.");
        return Encoding.UTF8.GetBytes("<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"no\"?>\n" + root.ToString(SaveOptions.DisableFormatting));
    }
}