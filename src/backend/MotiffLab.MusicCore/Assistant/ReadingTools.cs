using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Assistant.ToolArguments;

namespace MotiffLab.MusicCore.Assistant;

/// <summary>The tools that read: the piece's digest, a range's facts, notes, chords and Check flags.</summary>
internal static class ReadingTools
{
    internal static IEnumerable<AssistantTool> All()
    {
        ToolSchema range = ToolSchema.Object(
            ("bars", BarsSchema, "The bars to read, at most 32."),
            ("hand", HandSchema, "One hand, or both."));
        ToolSchema bars = ToolSchema.Object(("bars", BarsSchema, "The bars to read, at most 32."));
        yield return new AssistantTool(
            "piece.describe",
            ToolKind.Read,
            "The digest of the whole piece, each fact with an id to cite: its bars and meters, the keys, the map's summary, the sections and what they share, the tempo, each hand's range, the densest bars, the bars of new material, the openings that come back, the chords of each section, where the music stops (its closes) and the open Check flags.",
            ToolSchema.Object(),
            static (piece, _) => ToolResult.Read(json => FactsDigest.OfPiece(piece).Write(json)));
        yield return new AssistantTool(
            "facts.get",
            ToolKind.Read,
            "The facts digest of a range: meter and key, the strongest facts music-core found with their certainty and places (note addresses), the chords, the Check flags and each hand's range. Link only the ids it lists, as written: each starts with the bars and the hand it was read in.",
            range,
            static (piece, parameters) => Ranged(piece, parameters, notes: true, (from, to) => ToolResult.Read(json => FactsDigest.OfRange(piece, from, to, HandOf(parameters)).NamedByRange().Write(json))));
        yield return new AssistantTool(
            "notes.list",
            ToolKind.Read,
            "The notes of a range, each by its address (bar.hand.index, such as 7.R.4), with pitch, where it starts in its bar and its length (fractions of a whole note), velocity and whether it was recognised or imported.",
            range,
            static (piece, parameters) => Ranged(piece, parameters, notes: true, (from, to) => ToolResult.Read(json => WriteNotes(json, piece, piece.Read(from, to, HandOf(parameters))))));
        yield return new AssistantTool(
            "harmony.chords",
            ToolKind.Read,
            "The chords music-core reads in a range, in time order, with their place, confidence (0-100), alternatives and the notes (addresses) they rest on. Chords are inferred, never imported; one with \"own\" is the musician's, to be told as theirs. They have no ids: to link one, read its bars with facts.get.",
            bars,
            static (piece, parameters) => Ranged(piece, parameters, notes: false, (from, to) => ToolResult.Read(json => WriteChords(json, piece, piece.Read(from, to)))));
        yield return new AssistantTool(
            "check.flags",
            ToolKind.Read,
            "The Check flags of a range: the bars worth checking against the page or the recording, why, and whether the player resolved them. Only the player resolves a flag.",
            bars,
            static (piece, parameters) => Ranged(piece, parameters, notes: false, (from, to) => ToolResult.Read(json => WriteFlags(json, piece, from, to))));
    }

    private static void WriteNotes(Utf8JsonWriter json, AssistantPiece piece, RangeReading reading)
    {
        json.WriteStartObject();
        json.WriteStartArray("notes");
        foreach (Note note in InOrder(piece, reading))
        {
            WriteNote(json, piece, note);
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    /// <summary>The range's notes by their addresses: bar, hand, place in the bar.</summary>
    internal static IEnumerable<Note> InOrder(AssistantPiece piece, RangeReading reading) => reading.NotesOf(piece.Notes)
        .OrderBy(note => piece.Addresses.AddressOf(note.Id)!.Value.Bar)
        .ThenBy(note => piece.Addresses.AddressOf(note.Id)!.Value.Line, StringComparer.Ordinal)
        .ThenBy(note => piece.Addresses.AddressOf(note.Id)!.Value.Index);

    /// <summary>One note as the model is given it: its address, pitch, place in its bar, length, velocity and provenance.</summary>
    internal static void WriteNote(Utf8JsonWriter json, AssistantPiece piece, Note note)
    {
        json.WriteStartObject();
        json.WriteString("address", piece.Addresses.TextOf(note.Id));
        json.WriteString("pitch", note.Pitch.ToString());
        json.WriteNumber("midi", note.Pitch.MidiNumber);
        json.WriteString("at", NoteAddressBook.Fraction(piece.Addresses.InBar(note.Span.Onset)));
        json.WriteString("length", NoteAddressBook.Fraction(note.Span.Duration));
        json.WriteNumber("velocity", note.Velocity);
        json.WriteString("provenance", ToolSchema.Camel(note.Attribution.Provenance.ToString()));
        if (note.Hand is { Attribution.Provenance: Provenance.Inferred })
        {
            json.WriteBoolean("handInferred", true);
        }

        json.WriteEndObject();
    }

    private static void WriteChords(Utf8JsonWriter json, AssistantPiece piece, RangeReading reading)
    {
        MusicalKey spelling = reading.Motif.Key?.Key ?? MusicalKey.CMajor;
        json.WriteStartObject();
        json.WriteStartArray("chords");
        foreach (ChordSpan chord in reading.Harmony.Chords)
        {
            MetricPosition at = piece.Meter.ToPosition(chord.Span.Onset);
            json.WriteStartObject();
            json.WriteNumber("bar", at.Bar);
            json.WriteNumber("beat", at.Beat);
            json.WriteString("symbol", chord.Symbol(spelling));
            json.WriteString("bass", chord.Bass.ToString());
            json.WriteNumber("confidence", chord.Confidence);
            json.WriteBoolean("uncertain", chord.IsUncertain);
            if (chord.Own is not null)
            {
                json.WriteBoolean("own", true);
            }

            json.WriteString("length", NoteAddressBook.Fraction(chord.Span.Duration));
            json.WriteStartArray("alternatives");
            foreach (ChordLabel alternative in chord.Alternatives)
            {
                json.WriteStringValue(alternative.Symbol(spelling));
            }

            json.WriteEndArray();
            json.WriteStartArray("notes");
            foreach (string id in chord.NoteIds)
            {
                json.WriteStringValue(piece.Addresses.TextOf(id));
            }

            json.WriteEndArray();
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    private static void WriteFlags(Utf8JsonWriter json, AssistantPiece piece, int from, int to)
    {
        json.WriteStartObject();
        json.WriteStartArray("flags");
        foreach (CheckFlag flag in piece.Check.Where(flag => flag.Bar >= from && flag.Bar <= to).OrderBy(static flag => flag.Bar).ThenBy(static flag => flag.Reason))
        {
            json.WriteStartObject();
            json.WriteNumber("bar", flag.Bar);
            json.WriteString("reason", ToolSchema.Camel(flag.Reason.ToString()));
            json.WriteString("source", ToolSchema.Camel(flag.Source.ToString()));
            json.WriteString("name", CheckFlag.NameOf(flag.Reason, piece.Words));
            json.WriteString("explanation", CheckFlag.Explain(flag.Reason, piece.Words));
            json.WriteBoolean("resolved", flag.Resolved);
            json.WriteEndObject();
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }
}