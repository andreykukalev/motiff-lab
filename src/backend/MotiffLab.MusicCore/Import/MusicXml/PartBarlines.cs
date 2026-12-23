using System.Xml.Linq;

using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Import.MusicXml;

/// <summary>What one part's <c>&lt;barline&gt;</c>s say: repeat signs, the endings' brackets, bar lines other than single.</summary>
internal sealed class PartBarlines(int part, ImportIssueCollector issues)
{
    /// <summary>The bracket started and not stopped yet: the bar line it starts at, by the measure after it.</summary>
    private (int Line, string? Label, bool IsHidden)? _open;

    public List<PartRepeat> Repeats { get; } = [];

    public List<PartEnding> Endings { get; } = [];

    public List<PartBarline> Styles { get; } = [];

    public void Read(XElement barline, int measureIndex)
    {
        string location = barline.Attribute("location")?.Value.Trim() ?? "right";
        if (location == "middle")
        {
            return;
        }

        bool isAtEnd = location == "right";
        XElement? repeat = barline.Element("repeat");
        if (XmlValues.Trimmed(barline.Element("bar-style")?.Value) is { } style && style != "regular")
        {
            Styles.Add(new PartBarline(measureIndex, isAtEnd, style, repeat is not null));
        }

        if (barline.Element("ending") is { } ending)
        {
            ReadEnding(ending, isAtEnd ? measureIndex + 1 : measureIndex);
        }

        MusicXmlRepeatDirection? direction = repeat?.Attribute("direction")?.Value.Trim() switch
        {
            "forward" => MusicXmlRepeatDirection.Forward,
            "backward" => MusicXmlRepeatDirection.Backward,
            _ => null,
        };
        if (direction is { } value)
        {
            Repeats.Add(new PartRepeat(measureIndex, isAtEnd, value));
        }
    }

    /// <summary>The part is read: an ending never stopped keeps its own measure.</summary>
    public void Finish() => LeaveOpen();

    /// <summary>A start opens a bracket and the next stop closes it, with a hook or ("discontinue") without; a stop with no start is left out.</summary>
    private void ReadEnding(XElement ending, int line)
    {
        string? type = ending.Attribute("type")?.Value.Trim();
        if (type == "start")
        {
            LeaveOpen();
            bool isHidden = string.Equals(ending.Attribute("print-object")?.Value.Trim(), "no", StringComparison.Ordinal);
            _open = (line, LabelOf(ending), isHidden);
        }
        else if (type is "stop" or "discontinue")
        {
            if (_open is null)
            {
                issues.Add(ImportIssueKind.Repaired, MusicXmlIssueCodes.EndingUnmatched, part);
            }

            Close(line, isClosed: type == "stop");
        }
    }

    /// <summary>The bracket's text as the file writes it, else its numbers: "1,2" as "1, 2.".</summary>
    private static string? LabelOf(XElement ending)
    {
        string[] numbers = (ending.Attribute("number")?.Value ?? "").Split(',', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries);
        return XmlValues.Trimmed(ending.Value) ?? (numbers.Length > 0 ? string.Join(", ", numbers) + "." : null);
    }

    /// <summary>A bracket still open where another starts or the part ends: over its own measure, with no hook, and reported.</summary>
    private void LeaveOpen()
    {
        if (_open is { } open)
        {
            issues.Add(ImportIssueKind.Repaired, MusicXmlIssueCodes.EndingUnmatched, part);
            Close(open.Line + 1, isClosed: false);
        }
    }

    private void Close(int line, bool isClosed)
    {
        if (_open is { IsHidden: false } open && open.Line < line)
        {
            Endings.Add(new PartEnding(open.Line, line, open.Label, isClosed));
        }

        _open = null;
    }
}