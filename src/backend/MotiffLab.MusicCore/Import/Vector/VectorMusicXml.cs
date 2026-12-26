using System.Globalization;
using System.Text;
using System.Xml;
using System.Xml.Linq;

using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Import.Vector;

/// <summary>
/// Writes the bars read from one page as MusicXML, the shape the scan server's engines give (decision record 0029): one
/// partwise part with a staff per printed staff, 480 divisions a quarter, each staff's voices one after another with a
/// backup between them, each note's beam as read, and the time a voice skips, up to the bar's end, as a
/// <c>&lt;forward&gt;</c> in that voice, so that every voice adds up to the bar. The
/// first bar holds the clefs, key and meter in force, so the page stands on its own and <see cref="ScanJoin"/> joins it
/// with the others. The first bar of each line begins with <c>&lt;print new-system="yes"/&gt;</c>, and the page's size, its margins and
/// the height of a staff stand in <c>defaults</c>, so the notes can stand on the lines of the paper (decision record 0047).
/// </summary>
internal static class VectorMusicXml
{
    private const int Divisions = 480;

    /// <summary>The page as MusicXML.</summary>
    /// <param name="bars">The page's bars, timed.</param>
    /// <param name="staves">How many staves the part has.</param>
    /// <param name="opening">The clefs, key and meter in force where the page starts.</param>
    /// <param name="paper">The size of the page and of its notes.</param>
    public static byte[] Write(IReadOnlyList<VectorBar> bars, int staves, (IReadOnlyList<VectorClef> Clefs, int Fifths, VectorMeter? Meter) opening, PrintedPaper paper)
    {
        var part = new XElement("part", new XAttribute("id", "P1"));
        for (int index = 0; index < bars.Count; index++)
        {
            part.Add(Measure(bars[index], index + 1, staves, index == 0 ? opening : null));
        }

        var score = new XElement("score-partwise", new XAttribute("version", "4.0"),
            new XElement("identification", new XElement("encoding", new XElement("software", VectorReader.EngineAndVersion))),
            paper.Defaults(),
            new XElement("part-list", new XElement("score-part", new XAttribute("id", "P1"), new XElement("part-name", "Piano"))),
            part);
        using var stream = new MemoryStream();
        using (var writer = XmlWriter.Create(stream, new XmlWriterSettings { Encoding = new UTF8Encoding(false), Indent = true }))
        {
            new XDocument(new XDeclaration("1.0", "UTF-8", null), score).Save(writer);
        }

        return stream.ToArray();
    }

    private static XElement Measure(VectorBar bar, int number, int staves, (IReadOnlyList<VectorClef> Clefs, int Fifths, VectorMeter? Meter)? opening)
    {
        var measure = new XElement("measure", new XAttribute("number", Text(number)), bar.StartsLine ? PrintedPaper.LineStart() : null);
        XElement? attributes = Attributes(bar, staves, opening);
        if (attributes is not null)
        {
            measure.Add(attributes);
        }

        (ILookup<VectorEvent, XElement> before, ILookup<int, XElement> after) = Signs(bar);
        int position = 0;
        // The bar ends where its longest voice does.
        int end = bar.Staves.SelectMany(events => events).Where(item => !item.Grace).Select(item => item.Onset + item.Ticks).DefaultIfEmpty(0).Max();
        foreach (IGrouping<int, VectorEvent> voice in bar.Staves.SelectMany(events => events).GroupBy(item => item.Voice).OrderBy(group => group.Key))
        {
            if (position > 0)
            {
                measure.Add(new XElement("backup", new XElement("duration", Text(position))));
                position = 0;
            }

            VectorEvent[] ordered = [.. voice.OrderBy(item => item.Onset).ThenBy(item => item.Grace ? 0 : 1).ThenBy(item => item.X)];
            Dictionary<VectorEvent, string> beams = Beams(ordered);
            foreach (VectorEvent item in ordered)
            {
                if (item.Onset > position)
                {
                    measure.Add(Forward(item.Onset - position, item));
                    position = item.Onset;
                }

                measure.Add(before[item]);
                measure.Add(Notes(item, beams.GetValueOrDefault(item)));
                position += item.Ticks;
            }

            if (end > position)
            {
                measure.Add(Forward(end - position, ordered[0]));
                position = end;
            }

            measure.Add(after[voice.Key]);
        }

        if (bar.HasGraceNotes && !bar.HasSmallNotesOfTheirOwn)
        {
            ScanMerge.Mark(measure, MusicXmlImport.GraceAsPrintedMark);
        }

        if (bar.Doubtful)
        {
            ScanMerge.Mark(measure, MusicXmlImport.DoubtfulMark);
        }

        return measure;
    }

    /// <summary>
    /// The clefs and metronome marks among the bar's notes: those before a note or rest, and, by voice, the clefs after the last
    /// of their staff, which its first voice writes.
    /// </summary>
    private static (ILookup<VectorEvent, XElement> Before, ILookup<int, XElement> After) Signs(VectorBar bar)
    {
        var clefs = bar.Clefs.Select(clef => (At: clef.Next(bar), Voice: bar.Staves[clef.Staff].Select(static item => item.Voice).DefaultIfEmpty(0).Min(), Sign: new XElement("attributes", Clef(clef.Clef, clef.Staff + 1)))).ToList();
        IEnumerable<(VectorEvent At, XElement Sign)> tempos = bar.Tempos.Select(static tempo => (tempo.At, Metronome(tempo.Tempo)));
        return (clefs.Where(static clef => clef.At is not null).Select(static clef => (At: clef.At!, clef.Sign)).Concat(tempos).ToLookup(static sign => sign.At, static sign => sign.Sign),
            clefs.Where(static clef => clef.At is null).ToLookup(static clef => clef.Voice, static clef => clef.Sign));
    }

    /// <summary>A metronome mark as printed, with the tempo it plays at.</summary>
    private static XElement Metronome(PrintedTempo tempo) => new("direction", new XAttribute("placement", "above"),
        new XElement("direction-type", new XElement("metronome",
            new XElement("beat-unit", tempo.Unit), Enumerable.Range(0, tempo.Dots).Select(static _ => new XElement("beat-unit-dot")), new XElement("per-minute", tempo.PerMinute))),
        new XElement("staff", Text(1)),
        new XElement("sound", new XAttribute("tempo", tempo.QuartersPerMinute.ToString("0.###", CultureInfo.InvariantCulture))));

    /// <summary>Time the voice of <paramref name="item"/> skips, in that voice and on its staff.</summary>
    private static XElement Forward(int duration, VectorEvent item) =>
        new("forward", new XElement("duration", Text(duration)), new XElement("voice", Text(item.Voice)), new XElement("staff", Text(item.Staff + 1)));

    private static XElement? Attributes(VectorBar bar, int staves, (IReadOnlyList<VectorClef> Clefs, int Fifths, VectorMeter? Meter)? opening)
    {
        var attributes = new XElement("attributes");
        if (opening is not null)
        {
            attributes.Add(new XElement("divisions", Text(Divisions)));
        }

        int? fifths = bar.Fifths ?? opening?.Fifths;
        if (fifths is { } key)
        {
            attributes.Add(new XElement("key", new XElement("fifths", Text(key))));
        }

        if ((bar.Meter ?? opening?.Meter) is { } meter)
        {
            attributes.Add(new XElement("time", new XElement("beats", Text(meter.Beats)), new XElement("beat-type", Text(meter.BeatType))));
        }

        if (opening is { } first)
        {
            attributes.Add(new XElement("staves", Text(staves)));
        }

        attributes.Add(OpeningClefs(bar, staves, opening?.Clefs));
        // Clefs at the bar's start are written here; the writer puts the rest among the notes.
        bar.Clefs.RemoveAll(change => !bar.Staves[change.Staff].Any(item => item.X < change.X));
        return attributes.HasElements ? attributes : null;
    }

    /// <summary>
    /// The clefs written at the bar's start: on a page's first bar every staff's, the one printed before its first note or
    /// else the one in force; on another bar only those printed before the staff's first note.
    /// </summary>
    private static IEnumerable<XElement> OpeningClefs(VectorBar bar, int staves, IReadOnlyList<VectorClef>? inForce)
    {
        bool AtStart(ClefChange change) => !bar.Staves[change.Staff].Any(item => item.X < change.X);
        if (inForce is null)
        {
            return bar.Clefs.Where(AtStart).Select(change => Clef(change.Clef, change.Staff + 1));
        }

        return Enumerable.Range(0, staves).Select(staff =>
        {
            ClefChange? printed = bar.Clefs.Where(change => change.Staff == staff && AtStart(change)).Cast<ClefChange?>().FirstOrDefault();
            VectorClef clef = printed?.Clef ?? (staff < inForce.Count ? inForce[staff] : staff == 0 ? VectorClef.Treble : VectorClef.Bass);
            return Clef(clef, staff + 1);
        });
    }

    private static XElement Clef(VectorClef clef, int staff)
    {
        var element = new XElement("clef", new XAttribute("number", Text(staff)), new XElement("sign", clef.Sign.ToString()), new XElement("line", Text(clef.Line)));
        if (clef.Octave != 0)
        {
            element.Add(new XElement("clef-octave-change", Text(clef.Octave)));
        }

        return element;
    }

    /// <summary>
    /// Where each of a voice's notes stands under its beam, as MusicXML writes the first beam: "begin", "continue" or "end";
    /// a beam with one note of the voice under it is left out.
    /// </summary>
    private static Dictionary<VectorEvent, string> Beams(VectorEvent[] voice)
    {
        var beams = new Dictionary<VectorEvent, string>();
        foreach (IGrouping<int, VectorEvent> beam in voice.Where(item => item.Beam >= 0 && !item.Rest && !item.Grace).GroupBy(item => item.Beam))
        {
            VectorEvent[] under = [.. beam];
            for (int index = 0; under.Length >= 2 && index < under.Length; index++)
            {
                beams[under[index]] = index == 0 ? "begin" : index == under.Length - 1 ? "end" : "continue";
            }
        }

        return beams;
    }

    private static IEnumerable<XElement> Notes(VectorEvent item, string? beam)
    {
        if (item.Rest)
        {
            yield return Note(item, null, 0, null);
            yield break;
        }

        for (int index = 0; index < item.Pitches.Count; index++)
        {
            yield return Note(item, item.Pitches[index], index, index == 0 ? beam : null);
        }
    }

    /// <param name="index">Which note of its chord it is; a fermata is written on the first.</param>
    /// <param name="beam">Where the note stands under its beam, written on a chord's first note; null for none.</param>
    private static XElement Note(VectorEvent item, VectorPitch? pitch, int index, string? beam)
    {
        var note = new XElement("note");
        if (item.Grace)
        {
            note.Add(new XElement("grace", new XAttribute("slash", "yes")));
        }

        if (index > 0)
        {
            note.Add(new XElement("chord"));
        }

        note.Add(pitch is { } written ? Pitch(written) : item.WholeBar ? new XElement("rest", new XAttribute("measure", "yes")) : new XElement("rest"));
        if (!item.Grace)
        {
            note.Add(new XElement("duration", Text(item.Ticks)));
        }

        note.Add(Ties(pitch, "tie"));
        note.Add(new XElement("voice", Text(item.Voice)), new XElement("type", Type(item.WholeBar ? 1920 : item.Written)));
        note.Add(Enumerable.Range(0, item.Dots).Select(_ => new XElement("dot")));
        if (item.Tuplet != (1, 1))
        {
            note.Add(new XElement("time-modification", new XElement("actual-notes", Text(item.Tuplet.Actual)), new XElement("normal-notes", Text(item.Tuplet.Normal))));
        }

        if (item.StemUp is { } up)
        {
            note.Add(new XElement("stem", up ? "up" : "down"));
        }

        note.Add(new XElement("staff", Text(item.Staff + 1)));
        if (beam is not null)
        {
            note.Add(new XElement("beam", new XAttribute("number", "1"), beam));
        }

        XElement[] notations = [.. Ties(pitch, "tied"), .. (index == 0 ? item.Fermatas : []).Select(static fermata => new XElement("fermata", new XAttribute("type", fermata == MusicGlyph.FermataBelow ? "inverted" : "upright")))];
        if (notations.Length > 0)
        {
            note.Add(new XElement("notations", notations));
        }

        return note;
    }

    private static XElement Pitch(VectorPitch pitch)
    {
        var element = new XElement("pitch", new XElement("step", pitch.Step.ToString()));
        if (pitch.Alter != 0)
        {
            element.Add(new XElement("alter", Text(pitch.Alter)));
        }

        element.Add(new XElement("octave", Text(pitch.Octave)));
        return element;
    }

    /// <summary>A tied pitch's tie elements (a note's "tie", its notations' "tied"), the stop before the start.</summary>
    private static IEnumerable<XElement> Ties(VectorPitch? pitch, string name)
    {
        if (pitch is { TieStop: true })
        {
            yield return new XElement(name, new XAttribute("type", "stop"));
        }

        if (pitch is { TieStart: true })
        {
            yield return new XElement(name, new XAttribute("type", "start"));
        }
    }

    private static string Type(int ticks) => ticks switch
    {
        >= 3840 => "breve",
        >= 1920 => "whole",
        >= 960 => "half",
        >= 480 => "quarter",
        >= 240 => "eighth",
        >= 120 => "16th",
        >= 60 => "32nd",
        _ => "64th",
    };

    private static string Text(int value) => value.ToString(CultureInfo.InvariantCulture);
}