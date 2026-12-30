using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.File.Legacy;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Projects.File.JsonRead;
using static MotiffLab.MusicCore.Projects.File.SpanCodec;
using static MotiffLab.MusicCore.Projects.File.UnknownEntities;

namespace MotiffLab.MusicCore.Projects.File;

/// <summary>The resume points in the project file (version 12): the places the musician left and how they were played.</summary>
internal static class ResumePointsCodec
{
    /// <summary>The fields of a resume point this build reads; a file's others are kept (version 18).</summary>
    private static readonly HashSet<string> s_fields = new(StringComparer.Ordinal)
    {
        "id", "name", "at", "passage", "anchor", "focused", "overlays", "tempoPercent", "hands", "loop", "createdAt", "lastActive",
    };

    /// <summary>A resume point's exact tempo in a file of version 28: not among the fields this build reads, so it is kept as the file held it.</summary>
    private const string TempoShare = "tempoShare";

    internal static void WriteResumePoints(Utf8JsonWriter json, Project project) =>
        WriteList(json, "resumePoints", project.ResumePoints, KeptUnknown(project.Unknown, "resumePoints", project.ResumePoints.Select(static point => point.Id), null, out _), point =>
        {
            json.WriteStartObject();
            json.WriteString("id", point.Id);
            if (point.Name is { } pointName)
            {
                json.WriteString("name", pointName);
            }

            json.WriteNumber("at", point.At.Value);
            if (point.Passage is { } passage)
            {
                json.WriteStartObject("passage");
                WriteRange(json, passage.Span, passage.Filter);
                json.WriteEndObject();
            }

            json.WriteBoolean("focused", point.Focused);
            JsonWrite.Texts(json, "overlays", point.Overlays.Select(static overlay => overlay.ToString()));
            IReadOnlyList<UnknownField> unknown = project.UnknownFieldsAt(FieldsPath("resumePoints", point.Id));
            // A later version's exact share stands in the place of the percent it was read as, and is written back below.
            if (!project.IsReadOnly || !unknown.Any(static field => field.Name == TempoShare))
            {
                json.WriteNumber("tempoPercent", point.TempoPercent);
            }

            if (point.Hands is { } hands)
            {
                json.WriteString("hands", hands.ToString());
            }

            json.WriteBoolean("loop", point.Loop);
            json.WriteString("createdAt", point.CreatedAt.ToString("O", CultureInfo.InvariantCulture));
            json.WriteString("lastActive", point.LastActive.ToString("O", CultureInfo.InvariantCulture));
            WriteUnknownFields(json, unknown);
            json.WriteEndObject();
        });

    /// <summary>"tempoPercent"; in its place, in a file of version 28, the nearest whole percent this build plays to the exact "tempoShare" (1 is the piece's own tempo).</summary>
    private static int TempoPercentOf(JsonElement point)
    {
        if (point.TryGetProperty("tempoPercent", out _) || !point.TryGetProperty(TempoShare, out JsonElement share))
        {
            return Integer(point, "tempoPercent");
        }

        return share.ValueKind == JsonValueKind.Number && share.TryGetDecimal(out decimal exact) && exact is > 0 and <= 10
            ? Math.Clamp((int)Math.Round(exact * 100, MidpointRounding.AwayFromZero), ResumePoint.MinTempoPercent, ResumePoint.MaxTempoPercent)
            : throw Damaged("resume points");
    }

    /// <summary>The resume points of a file of any version: before version 12 its sessions, before version 8 none; two of one id are damage.</summary>
    internal static List<ResumePoint> ReadResumePoints(JsonElement work, int version, Unknowns unknowns)
    {
        List<ResumePoint> points = version >= 12
            ? ReadList(Property(work, "resumePoints", JsonValueKind.Array), "resumePoints", ReadResumePoint, unknowns, s_fields)
            : version >= 8 ? Property(work, "sessions", JsonValueKind.Array).EnumerateArray().Select(EarlierFile.ReadSessionAsResumePoint).ToList() : [];
        return points.Select(static point => point.Id).Distinct(StringComparer.Ordinal).Count() == points.Count ? points : throw Damaged("resume points");
    }

    private static ResumePoint ReadResumePoint(JsonElement point)
    {
        Expect(point, JsonValueKind.Object, "resume points");
        SavedPassage? passage = null;
        if (point.TryGetProperty("passage", out _))
        {
            (TickSpan span, SelectionFilter filter) = ReadRange(Property(point, "passage", JsonValueKind.Object), "resume point passage");
            passage = new SavedPassage(span, filter);
        }

        long at = Long(point, "at");
        List<Overlay> overlays = Property(point, "overlays", JsonValueKind.Array)
            .EnumerateArray()
            .Select(overlay => overlay.ValueKind == JsonValueKind.String && TryName(overlay.GetString(), out Overlay value) ? value : throw Damaged("resume point overlays"))
            .ToList();
        try
        {
            return new ResumePoint(
                Text(point, "id"),
                point.TryGetProperty("name", out _) ? Text(point, "name") : null,
                at >= 0 ? new Tick(at) : throw Damaged("resume point"),
                passage,
                Boolean(point, "focused"),
                overlays,
                TempoPercentOf(point),
                point.TryGetProperty("hands", out _) ? Name<Hand>(point, "hands") : null,
                Boolean(point, "loop"),
                JsonRead.Time(point, "createdAt"),
                JsonRead.Time(point, "lastActive"));
        }
        catch (ArgumentException)
        {
            throw Damaged("resume point");
        }
    }
}