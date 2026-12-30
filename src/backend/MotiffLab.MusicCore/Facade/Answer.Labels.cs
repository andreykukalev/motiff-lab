using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.File;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>What the facade answers of the labels of приёмы (decision record 0044): a piece's labelled places and what its file keeps of them.</summary>
internal static partial class Answer
{
    /// <summary>
    /// "places": each place that carries a label, by where it starts: {"onset", "end", "firstBar", "lastBar", "address" and
    /// "addressSpoken" (<see cref="PlaceAnswer.Address"/>; all four null where the piece's bars are not known), "name" (the
    /// musician's name of their phrase or part when the place is exactly one; else null), "labels": [{"name", "at"}] in the
    /// order they were put, "sign" {"tick", "above"} where the musician led their sign (<see cref="LabelSign"/>), "draft" (whether the place has a draft: false until the drafts stage says what that is)}; and
    /// "state", what the file keeps (<see cref="LabelState"/>).
    /// </summary>
    public static void Labels(Utf8JsonWriter json, IReadOnlyList<PlaceLabel> labels, OwnPhrases phrases, ImportedPiece? piece, Words words)
    {
        json.WriteStartArray("places");
        foreach (IGrouping<TickSpan, PlaceLabel> place in labels.GroupBy(static label => label.Span))
        {
            json.WriteStartObject();
            json.WriteNumber("onset", place.Key.Onset.Value);
            json.WriteNumber("end", place.Key.End.Value);
            OptionalNumber(json, "firstBar", piece?.Meter.BarAt(place.Key.Onset).Number);
            OptionalNumber(json, "lastBar", piece?.Meter.BarAt(new Tick(place.Key.End.Value - 1)).Number);
            PlaceAnswer.Address(json, place.Key, piece, words);
            json.WriteString("name", phrases.Matching(place.Key) is { } own ? own.Part is { } part ? part.Name : own.Phrase.Name : null);
            json.WriteStartArray("labels");
            foreach (PlaceLabel label in place.OrderBy(static label => label.At))
            {
                json.WriteStartObject();
                json.WriteString("name", label.Name);
                json.WriteString("at", label.At.ToString("O", CultureInfo.InvariantCulture));
                json.WriteEndObject();
            }

            json.WriteEndArray();
            LabelsCodec.WriteSign(json, place.Select(static label => label.Sign).FirstOrDefault(static sign => sign is not null));
            json.WriteBoolean("draft", false);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        LabelState(json, "state", labels);
    }

    /// <summary>
    /// What a piece's file keeps of its labels: [{"onset", "end", "name", "at", "sign"}], one entry to a place and name. An edit
    /// answers the one before it as "previous" and takes one back with "restore" (Undo, Redo); a project's summary
    /// carries it as "labels", for the library's catalogue.
    /// </summary>
    public static void LabelState(Utf8JsonWriter json, string name, IReadOnlyList<PlaceLabel> labels)
    {
        json.WriteStartArray(name);
        foreach (PlaceLabel label in labels)
        {
            json.WriteStartObject();
            json.WriteNumber("onset", label.Span.Onset.Value);
            json.WriteNumber("end", label.Span.End.Value);
            json.WriteString("name", label.Name);
            json.WriteString("at", label.At.ToString("O", CultureInfo.InvariantCulture));
            LabelsCodec.WriteSign(json, label.Sign);
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }
}