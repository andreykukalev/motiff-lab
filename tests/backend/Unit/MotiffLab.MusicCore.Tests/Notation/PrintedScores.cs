using System.Text;
using System.Xml.Linq;

using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Tests.Notation;

/// <summary>Small synthetic scores for the tests of notes written as printed, at 12 divisions a quarter, and what is read from their pages.</summary>
internal static class PrintedScores
{
    internal static readonly XNamespace s_mei = "http://www.music-encoding.org/ns/mei";
    internal static readonly XNamespace s_xml = "http://www.w3.org/XML/1998/namespace";

    /// <summary>A note: step and octave, length in 12ths of a quarter, its type, and what else it writes (dots, ties, stem, beam…).</summary>
    internal static string N(string pitch, int duration, string type, string voice = "1", int staff = 1, string more = "", bool chord = false) =>
        $"<note>{(chord ? "<chord/>" : "")}<pitch><step>{pitch[0]}</step><octave>{pitch[1]}</octave></pitch><duration>{duration}</duration><voice>{voice}</voice><type>{type}</type>{more}<staff>{staff}</staff></note>";

    internal static string R(int duration, string type, string voice = "1", int staff = 1, string more = "") =>
        $"<note><rest/><duration>{duration}</duration><voice>{voice}</voice><type>{type}</type>{more}<staff>{staff}</staff></note>";

    internal static string Back(int duration) => $"<backup><duration>{duration}</duration></backup>";

    internal static string Forward(int duration, string voice) => $"<forward><duration>{duration}</duration><voice>{voice}</voice><staff>1</staff></forward>";

    internal const string Triplet = "<time-modification><actual-notes>3</actual-notes><normal-notes>2</normal-notes></time-modification>";

    internal static string Tie(string type) => $"<tie type=\"{type}\"/>";

    internal static string Beam(string where) => $"<beam number=\"1\">{where}</beam>";

    internal static MusicXmlImport Score(int staves, string time, params string[] measures)
    {
        var xml = new StringBuilder("<?xml version=\"1.0\"?><score-partwise version=\"4.0\"><part-list><score-part id=\"P1\"><part-name>Piano</part-name></score-part></part-list><part id=\"P1\">");
        string[] meter = time.Split('/');
        for (int index = 0; index < measures.Length; index++)
        {
            xml.Append($"<measure number=\"{index + 1}\">");
            if (index == 0)
            {
                xml.Append($"<attributes><divisions>12</divisions><time><beats>{meter[0]}</beats><beat-type>{meter[1]}</beat-type></time><staves>{staves}</staves></attributes>");
            }

            xml.Append(measures[index]).Append("</measure>");
        }

        return MusicXmlImporter.Import(Encoding.UTF8.GetBytes(xml.Append("</part></score-partwise>").ToString()));
    }

    internal static XDocument Printed(MusicXmlImport import) => XDocument.Parse(NotationGenerator.FromMusicXml(import).Mei);

    internal static XElement Bar(XDocument mei, int number, int staff = 1) =>
        mei.Descendants(s_mei + "measure").Single(measure => (string?)measure.Attribute("n") == number.ToString(System.Globalization.CultureInfo.InvariantCulture))
            .Elements(s_mei + "staff").Single(element => (int)element.Attribute("n")! == staff);

    internal static string[] Ids(XElement element) => [.. element.Descendants(s_mei + "note").Select(note => (string)note.Attribute(s_xml + "id")!)];
}