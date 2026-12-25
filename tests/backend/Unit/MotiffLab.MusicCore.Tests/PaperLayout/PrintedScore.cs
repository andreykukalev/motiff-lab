using System.Text;

using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Tests.PaperLayout;

/// <summary>A score of whole notes in 4/4 as another program writes one, with the breaks of its lines and pages marked.</summary>
internal static class PrintedScore
{
    /// <summary>One bar of 4/4, in ticks.</summary>
    public const long BarTicks = 1920;

    /// <summary>A staff of 7 mm on a page 210 mm wide with margins of 14 mm on either side.</summary>
    public const string A4 = "<defaults><scaling><millimeters>7</millimeters><tenths>40</tenths></scaling><page-layout><page-height>1697</page-height><page-width>1200</page-width>"
        + "<page-margins type=\"both\"><left-margin>80</left-margin><right-margin>80</right-margin><top-margin>80</top-margin><bottom-margin>80</bottom-margin></page-margins></page-layout></defaults>";

    /// <summary>The score's bytes.</summary>
    /// <param name="bars">How many bars it has.</param>
    /// <param name="lines">The bars, from 1, marked as beginning a line.</param>
    /// <param name="pages">The bars marked as beginning a page.</param>
    /// <param name="pickup">Whether the first bar is a pickup of one quarter.</param>
    /// <param name="defaults">Its <c>defaults</c>, if any.</param>
    public static byte[] Xml(int bars, int[] lines, int[]? pages = null, bool pickup = false, string defaults = "")
    {
        StringBuilder xml = new StringBuilder("<score-partwise version=\"4.0\">").Append(defaults)
            .Append("<part-list><score-part id=\"P1\"><part-name>Piano</part-name></score-part></part-list><part id=\"P1\">");
        for (int bar = 1; bar <= bars; bar++)
        {
            bool line = lines.Contains(bar), page = pages?.Contains(bar) == true, upbeat = pickup && bar == 1;
            string print = line || page ? $"<print{(line ? " new-system=\"yes\"" : "")}{(page ? " new-page=\"yes\"" : "")}/>" : "";
            string attributes = bar == 1 ? "<attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time><clef><sign>G</sign><line>2</line></clef></attributes>" : "";
            xml.Append($"<measure number=\"{(pickup ? bar - 1 : bar)}\"{(upbeat ? " implicit=\"yes\"" : "")}>{print}{attributes}")
                .Append($"<note><pitch><step>C</step><octave>5</octave></pitch><duration>{(upbeat ? 1 : 4)}</duration><type>{(upbeat ? "quarter" : "whole")}</type></note></measure>");
        }

        return Encoding.UTF8.GetBytes(xml.Append("</part></score-partwise>").ToString());
    }

    public static ImportedPiece Piece(byte[] xml) => PieceImporter.Import("printed.musicxml", xml).Piece!;
}
