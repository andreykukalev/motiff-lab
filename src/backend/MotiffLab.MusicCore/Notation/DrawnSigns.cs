using System.Globalization;
using System.Xml.Linq;

namespace MotiffLab.MusicCore.Notation;

/// <summary>A sign drawn in the selected bars (<see cref="DrawnSigns"/>): its kind, its line and where it is first drawn.</summary>
/// <param name="Kind">"timeSignature", "clef", "keySignature", "sharp", "slur", "dynamics", … (<see cref="SignCatalogue"/>).</param>
/// <param name="Text">One short line: the sign's name, a colon, and what it means or how to play it.</param>
/// <param name="Where">"bar 9"; «такт 9»; «в начале каждой строки» for a clef or a key signature the page repeats there.</param>
/// <param name="Bar">The bar it is first drawn in, for the page to show it there; null for one every line starts with.</param>
internal sealed record DrawnSign(string Kind, string Text, string Where, int? Bar)
{
    /// <summary>"Rest"; «Размер 3/8»: the line up to its first colon.</summary>
    public string Name => Text[..Text.IndexOf(": ", StringComparison.Ordinal)];

    /// <summary>"Silence for as long as that note would last": the rest of the line, a sentence of its own.</summary>
    public string Detail => Words.Capitalize(Text[(Text.IndexOf(": ", StringComparison.Ordinal) + 2)..]);
}

/// <summary>
/// «Как читать эти знаки» (v1.16 plan item 3, lead decision 6): the signs drawn in a stretch of bars, read from the MEI
/// music-core writes for the score (<see cref="MeiWriter"/>), so the list is exactly what the player sees and never the
/// source file's marks the score does not draw: what MeiWriter never writes (staccato, 8va) is never listed. Each
/// kind once, in the order of its first appearance, its line from <see cref="SignCatalogue"/>. The clef and the key
/// signature in force count as drawn, since each line of the page starts with them; the time signature only where it is
/// written, at the piece's start or a change. Not a textbook: only these signs, one short line each. Pure.
/// </summary>
internal static class DrawnSigns
{
    /// <summary>What the reading found so far: the order of the kinds and the first bar of each.</summary>
    private sealed class Found(int first, int last, Words words)
    {
        public List<DrawnSign> Signs { get; } = [];

        public int First => first;

        public int Last => last;

        public Words W => words;

        /// <summary>The dynamic levels in the order heard, said together in one line.</summary>
        public List<string> Levels { get; } = [];

        /// <summary>A sign first drawn in <paramref name="bar"/>, said to be there; with none, one every line starts with.</summary>
        public void Add(string kind, string text, int? bar)
        {
            if (Signs.All(sign => sign.Kind != kind))
            {
                Signs.Add(new DrawnSign(kind, text, bar is { } at ? W.Bars(at, at) : SignCatalogue.EveryLine(W), bar));
            }
        }
    }

    /// <summary>
    /// The signs drawn in bars <paramref name="first"/> to <paramref name="last"/> of <paramref name="mei"/>, an excerpt that
    /// may start a bar earlier: what that bar holds is not listed, only the clef, key and time signature it sets.
    /// </summary>
    /// <param name="atStart">Bar <paramref name="first"/> starts the piece: its time signature is drawn there.</param>
    public static IReadOnlyList<DrawnSign> Of(string mei, int first, int last, bool atStart, Words words)
    {
        ArgumentNullException.ThrowIfNull(mei);
        var found = new Found(first, last, words);
        int? bar = null;
        string? key = null;
        (string? Count, string? Unit, string? Key)? pending = null;
        foreach (XElement element in XDocument.Parse(mei).Descendants())
        {
            switch (element.Name.LocalName)
            {
                case "scoreDef" when bar is null:
                    key = Attribute(element, "keysig");
                    if (atStart && Attribute(element, "meter.count") is { } count && Attribute(element, "meter.unit") is { } unit)
                    {
                        found.Add("timeSignature", SignCatalogue.Meter(Number(count), Number(unit), words), first);
                    }

                    break;
                case "scoreDef":
                    pending = (Attribute(element, "meter.count"), Attribute(element, "meter.unit"), Attribute(element, "keysig"));
                    break;
                case "staffDef" when bar is null:
                    Clef(found, element, "clef.", null);
                    break;
                case "measure":
                    bar = Number(Attribute(element, "n") ?? "0");
                    key = Measure(found, bar.Value, pending, key, atStart);
                    AtBarLines(found, element, bar.Value);
                    pending = null;
                    break;
                default:
                    if (bar is { } at && at >= first && at <= last)
                    {
                        InBar(found, element, at);
                    }

                    break;
            }
        }

        if (found.Levels.Count > 0)
        {
            int index = found.Signs.FindIndex(static sign => sign.Kind == "dynamics");
            found.Signs[index] = found.Signs[index] with { Text = SignCatalogue.Dynamics(found.Levels, words) };
        }

        return found.Signs;
    }

    /// <summary>
    /// At a bar line: a time signature or key signature written again before a selected bar is listed as a change; at the
    /// first selected bar with none, the key signature in force, which every line starts with. Returns the key in force.
    /// </summary>
    private static string? Measure(Found found, int bar, (string? Count, string? Unit, string? Key)? change, string? key, bool atStart)
    {
        bool selected = bar >= found.First && bar <= found.Last;
        if (selected && change is { Count: { } count, Unit: { } unit })
        {
            found.Add("timeSignature", SignCatalogue.Meter(Number(count), Number(unit), found.W), bar);
        }

        if (change?.Key is { } changed)
        {
            if (selected)
            {
                found.Add("keySignature", SignCatalogue.Key(Fifths(changed), changed: true, found.W), bar);
            }

            return changed;
        }

        if (bar == found.First && key is { } inForce && Fifths(inForce) != 0)
        {
            found.Add("keySignature", SignCatalogue.Key(Fifths(inForce), changed: false, found.W), atStart ? bar : null);
        }

        return key;
    }

    /// <summary>What stands at a bar's lines and over it: an ending's bracket, the repeat signs, a double or final bar line.</summary>
    private static void AtBarLines(Found found, XElement measure, int bar)
    {
        if (bar < found.First || bar > found.Last)
        {
            return;
        }

        if (measure.Parent?.Name.LocalName == "ending")
        {
            found.Add("ending", SignCatalogue.Ending(found.W), bar);
        }

        if (Attribute(measure, "left") == "rptstart")
        {
            found.Add("repeatStart", SignCatalogue.RepeatStart(found.W), bar);
        }

        switch (Attribute(measure, "right"))
        {
            case "rptend":
                found.Add("repeatEnd", SignCatalogue.RepeatEnd(found.W), bar);
                break;
            case "dbl":
                found.Add("doubleLine", SignCatalogue.DoubleLine(found.W), bar);
                break;
            case "end":
                found.Add("finalLine", SignCatalogue.FinalLine(found.W), bar);
                break;
        }
    }

    /// <summary>A staff's clef, drawn at the start of every line, or one that takes its place in a bar.</summary>
    /// <param name="named">What its attributes' names start with: "clef." on a staff's definition, nothing on a clef.</param>
    private static void Clef(Found found, XElement element, string named, int? bar)
    {
        string kind = (Attribute(element, named + "shape"), Attribute(element, named + "line"), Attribute(element, named + "dis"), Attribute(element, named + "dis.place")) switch
        {
            ("TAB", _, _, _) => "tablature",
            ("G", "2", "8", "below") => "trebleOctave",
            ("G", "2", null, _) => "treble",
            ("F", "4", null, _) => "bass",
            _ => "",
        };
        if (kind.Length > 0)
        {
            found.Add(kind, SignCatalogue.Clef(kind, found.W), bar);
        }
    }

    /// <summary>The signs an element of a bar draws: its accidentals, dots, ties and grace, or the element itself.</summary>
    private static void InBar(Found found, XElement element, int bar)
    {
        if (element.Name.LocalName is "note" or "chord" or "rest")
        {
            Attributes(found, element, bar);
        }

        if (element.Name.LocalName == "clef")
        {
            Clef(found, element, "", bar);
        }

        if (SignCatalogue.Element(element, found.W) is { } sign)
        {
            found.Add(sign.Kind, sign.Text, bar);
        }

        if (element.Name.LocalName == "dynam")
        {
            string level = element.Value.Trim();
            if (!found.Levels.Contains(level, StringComparer.Ordinal))
            {
                found.Levels.Add(level);
            }

            found.Add("dynamics", "", bar);
        }
        else if (element.Name.LocalName == "dir" && SignCatalogue.Word(element.Value.Trim(), found.W) is { } word)
        {
            found.Add(word.Kind, word.Text, bar);
        }
    }

    /// <summary>A note's, chord's or rest's own signs: its accidental, dots, tie and whether it is a grace note.</summary>
    private static void Attributes(Found found, XElement element, int bar)
    {
        if (Attribute(element, "accid") is { } accid && SignCatalogue.Accidental(accid, found.W) is { } sign)
        {
            found.Add(sign.Kind, sign.Text, bar);
        }

        if (Attribute(element, "dots") is not null)
        {
            found.Add("dot", SignCatalogue.Dot(found.W), bar);
        }

        if (Attribute(element, "tie") is "i" or "m")
        {
            found.Add("tie", SignCatalogue.Tie(found.W), bar);
        }

        if (Attribute(element, "grace") is not null)
        {
            found.Add("grace", SignCatalogue.Grace(found.W), bar);
        }
    }

    /// <summary>An attribute's value by its local name, MEI's attributes being in no namespace.</summary>
    internal static string? Attribute(XElement element, string name) => element.Attribute(name)?.Value;

    private static int Number(string text) => int.Parse(text, CultureInfo.InvariantCulture);

    /// <summary>"2f" is −2, "3s" is 3, "0" is 0.</summary>
    private static int Fifths(string keysig) => keysig switch
    {
        "0" => 0,
        _ when keysig.EndsWith('f') => -Number(keysig[..^1]),
        _ => Number(keysig[..^1]),
    };
}