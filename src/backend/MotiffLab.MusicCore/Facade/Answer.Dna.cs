using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>The sections of the form, as Piece DNA (<see cref="DnaAnswer"/>) and the phrase marks write them.</summary>
internal static partial class Answer
{
    /// <summary>A section of the form, as Piece DNA and the phrase marks write it: its letter, its bars and the span a tap selects (at most 32 bars).</summary>
    public static void FormSection(Utf8JsonWriter json, DnaSection section, MeterMap? meter)
    {
        json.WriteString("id", section.Id);
        json.WriteString("label", section.Label);
        Passage(json, "passage", section.Span, section.FirstBar, section.LastBar);
        Span(json, "selectable", meter is null ? section.Span : FormAnalyzer.Selectable(section, meter));
        JsonWrite.Texts(json, "sharesWith", section.SharesWith);
    }
}