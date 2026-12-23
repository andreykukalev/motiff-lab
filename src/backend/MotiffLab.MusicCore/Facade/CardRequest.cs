using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// project.card on piece 0 (version 2.0, the library of «Полка»: brief 4.1.2, 6.8.2 item 1; canvas B-12, B-58, B-99):
/// what a piece's line in the library says of its music without opening the piece, worked out from its notes and never
/// saved. Only the notes are imported; nothing made from them is rebuilt, so a library of hundreds of lines asks it line by
/// line as they come into view.
/// </summary>
internal static class CardRequest
{
    /// <summary>The piece's own tempo, in percent of it.</summary>
    private const int WholeTempo = 100;

    /// <summary>
    /// The request's "file" (a project file's text), or "fileName" and "source" (base64, a file the app carries, such as the
    /// pieces it starts with), and "language" → {"card": {"key" ({"name", "inferred"}: the key the piece starts in, as the
    /// key lane reads it, the musician's own first, inferred where its mode or the whole key is read from the notes; null without notes), "meter"
    /// ("3/8", the first bar's; null without notes), "tempo" (the usual tempo in quarter notes a minute, whole, as the piece
    /// plays, the player's own tempo included; null without bars), "tempoInferred" (a recording's, worked out from its
    /// beat), "stopped" ({"address", "addressSpoken", "start"}: the resume point worked from last, its passage or the bar
    /// it is at, as <see cref="BarText"/> writes it for the screen («0.3–4.2») and says it, "start" when it is at the very
    /// start with no passage, and "tempoPercent" (null at the piece's own tempo), "loop" and "hands" as `resume` answers
    /// them, and "phrase" ({"number", "letter" (a part's, а, б… or a, b… by the language; null for the phrase whole),
    /// "name" (the musician's, or null)}: the musician's own phrase or part the resume point's passage is exactly, as
    /// <see cref="OwnPhrases.Matching"/> reads it; null for any other place); null for none or without notes)}}. A source
    /// that no longer imports answers the nulls; a file that is no project is `badRequest`.
    /// </summary>
    public static string Of(Request fields)
    {
        Words words = Words.For(fields.Text("language"));
        (ImportedPiece? piece, IReadOnlyList<Note> notes, ResumePoint? latest, OwnPhrases phrases, OwnReading own) = Read(fields);
        return Answer.Write(json =>
        {
            json.WriteStartObject("card");
            Key(json, piece, notes, own, words);
            Bars(json, piece, latest, phrases, words);
            json.WriteEndObject();
        });
    }

    private static (ImportedPiece? Piece, IReadOnlyList<Note> Notes, ResumePoint? Latest, OwnPhrases Phrases, OwnReading Own) Read(Request fields)
    {
        if (fields.Text("file") is null)
        {
            byte[] source = Source(fields.Required("source"));
            ImportedPiece? carried = PieceImporter.Import(fields.Required("fileName"), source).Piece;
            return (carried, carried?.Notes ?? [], null, OwnPhrases.None, OwnReading.None);
        }

        Project project = MusicCoreFacade.ProjectIn(fields);
        if (!project.HasNotes)
        {
            return (null, [], null, OwnPhrases.None, OwnReading.None);
        }

        try
        {
            ImportedPiece piece = OpenedProject.Read(project);
            // The notes as the piece opens on them (the corrections laid one by one), so the key is the one it shows.
            return (piece, project.Edits.ApplyEach(piece.Notes).Notes, project.RecentResumePoints.FirstOrDefault(), project.Phrases.In(piece.End), project.OwnReading);
        }
        catch (ProjectFileException)
        {
            return (null, [], null, OwnPhrases.None, OwnReading.None);
        }
    }

    private static byte[] Source(string base64)
    {
        try
        {
            return Convert.FromBase64String(base64);
        }
        catch (FormatException)
        {
            throw FacadeException.BadRequest("\"source\" must be base64.");
        }
    }

    private static void Key(Utf8JsonWriter json, ImportedPiece? piece, IReadOnlyList<Note> notes, OwnReading own, Words words)
    {
        DnaKey? key = piece is null ? null : PieceDna.OpeningKey(notes, piece.Meter, piece.Keys, piece.End, own);
        if (key is null)
        {
            json.WriteNull("key");
        }
        else
        {
            json.WriteStartObject("key");
            json.WriteString("name", key.Key.NameIn(words));
            json.WriteBoolean("inferred", key.ModeInferred || key.KeyInferred);
            json.WriteEndObject();
        }

        if (piece is null || notes.Count == 0)
        {
            json.WriteNull("meter");
            return;
        }

        json.WriteString("meter", piece.Meter.BarAt(notes.Min(note => note.Span.Onset)).Signature.ToString());
    }

    private static void Bars(Utf8JsonWriter json, ImportedPiece? piece, ResumePoint? latest, OwnPhrases phrases, Words words)
    {
        TempoProfile? tempo = piece is null ? null : TempoProfile.OfPiece(piece);
        if (tempo is null)
        {
            json.WriteNull("tempo");
        }
        else
        {
            json.WriteNumber("tempo", (int)Math.Round(tempo.Usual / 10m, MidpointRounding.AwayFromZero));
        }

        json.WriteBoolean("tempoInferred", tempo?.Inferred ?? false);
        if (piece is null || latest is null)
        {
            json.WriteNull("stopped");
            return;
        }

        BarSpan place = BarSpan.Of(piece.Meter, piece.End, latest.Passage?.Span ?? piece.Meter.BarAt(latest.At).Span);
        json.WriteStartObject("stopped");
        json.WriteString("address", BarText.OnScreen(words, piece.Meter).Span(place));
        json.WriteString("addressSpoken", BarText.Spoken(words).Span(place));
        json.WriteBoolean("start", latest.Passage is null && latest.At == Tick.Zero);
        // Null at the piece's own tempo, so a line says only how the musician played it differently.
        if (latest.TempoPercent == WholeTempo)
        {
            json.WriteNull("tempoPercent");
        }
        else
        {
            json.WriteNumber("tempoPercent", latest.TempoPercent);
        }

        json.WriteBoolean("loop", latest.Loop);
        json.WriteString("hands", latest.Hands is { } hands ? JsonWrite.Name(hands) : "both");
        Phrase(json, latest.Passage is { } passage ? phrases.Matching(passage.Span) : null, words);
        json.WriteEndObject();
    }

    /// <summary>"phrase": the musician's own phrase or part the place stopped at is exactly, by its number, a part's letter and the musician's name of it; null for any other place.</summary>
    private static void Phrase(Utf8JsonWriter json, OwnPlace? own, Words words)
    {
        if (own is null)
        {
            json.WriteNull("phrase");
            return;
        }

        json.WriteStartObject("phrase");
        json.WriteNumber("number", own.Phrase.Number);
        json.WriteString("letter", own.Part is { } part ? OwnPhrases.Letter(part.Index, words.IsRussian) : null);
        json.WriteString("name", own.Part is null ? own.Phrase.Name : own.Part.Name);
        json.WriteEndObject();
    }
}