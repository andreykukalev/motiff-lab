using System.Globalization;
using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assistant.Observations;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import.Scan;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>The key, the meter and the tempo the musician named where the notes did not say them, or said them wrong.</summary>
internal sealed class NamedPart() : ContextPart("named", ContextLayer.Musician, ConsentItem.Named,
    "The key signature (\"fifths\": sharps, or flats below 0), the time signature and the tempo (quarter notes a minute) the musician named themselves, each from its bar on: \"meter\" and \"fifths\" are what they say the page prints, \"key\" the key they say the music is in.")
{
    protected override PartItems Of(ContextQuestion question)
    {
        Project? project = question.Piece.Project;
        List<Action<Utf8JsonWriter>> items = [];
        foreach (ReadingMark mark in project?.Scan?.Marks ?? [])
        {
            if (mark.Kind == ReadingMarkKind.Meter)
            {
                items.Add(FromBar(mark.Bar, json => json.WriteString("meter", mark.Value)));
            }
            else if (mark.Kind == ReadingMarkKind.Key)
            {
                items.Add(FromBar(mark.Bar, json => json.WriteNumber("fifths", mark.Fifths)));
            }
        }

        foreach (OwnKey key in project?.OwnReading.Keys ?? [])
        {
            items.Add(FromBar(question.Piece.Meter.BarAt(key.From).Number, json => json.WriteString("key", key.Key.NameIn(question.Words))));
        }

        if (project?.PlayerTempo is { } tempo)
        {
            items.Add(FromBar(question.Piece.FirstBar, json => json.WriteNumber("tempo", tempo)));
        }

        return new(items);
    }
}

/// <summary>The musician's phrases, each with its parts and the names they gave.</summary>
internal sealed class PhrasesPart() : ContextPart("phrases", ContextLayer.Musician, ConsentItem.Work,
    "The musician's own phrases, numbered in order, with their parts by letter and the names they gave. The app sets none: where they end is the musician's reading, not a fact. None: they have marked none.")
{
    protected override PartItems Of(ContextQuestion question) => PartItems.OfWork(question, question.Piece.OwnPhrases.Phrases.Select(phrase => new PlacedItem(question.Piece.BarsOf(phrase.Span), json =>
    {
        JsonBars.WriteAddress(json, question.Piece, phrase.Span);
        json.WriteNumber("phrase", phrase.Number);
        WriteName(json, phrase.Name);
        if (phrase.Parts.Count > 0)
        {
            json.WriteStartArray("parts");
            foreach (OwnPart part in phrase.Parts)
            {
                json.WriteStartObject();
                json.WriteString("part", OwnPhrases.Letter(part.Index, question.Words.IsRussian));
                JsonBars.Write(json, question.Piece.BarsOf(part.Span));
                JsonBars.WriteAddress(json, question.Piece, part.Span);
                WriteName(json, part.Name);
                json.WriteEndObject();
            }

            json.WriteEndArray();
        }
    })));

    private static void WriteName(Utf8JsonWriter json, string? name)
    {
        if (name is not null)
        {
            json.WriteString("name", name);
        }
    }
}

/// <summary>The sections of the form the musician marked (decision record 0046).</summary>
internal sealed class SectionsPart() : ContextPart("sections", ContextLayer.Musician, ConsentItem.Work,
    "The sections of the form the musician marked, with the names they gave: two may bear one name. The app marks none: they are the musician's reading, not a fact. None: they have marked none.")
{
    protected override PartItems Of(ContextQuestion question) => PartItems.OfWork(question, (question.Piece.Project?.OwnReading.Sections ?? []).Select(section =>
        new PlacedItem(question.Piece.BarsOf(section.Span), json =>
        {
            JsonBars.WriteAddress(json, question.Piece, section.Span);
            if (section.Name is { } name)
            {
                json.WriteString("name", name);
            }
        })));
}

/// <summary>The chords the musician set on places (decision record 0046).</summary>
internal sealed class ChordsPart() : ContextPart("chords", ContextLayer.Musician, ConsentItem.Work,
    "The chords the musician set on places where the app read another or named none: what they hear there, to be used and named as theirs.")
{
    protected override PartItems Of(ContextQuestion question) => PartItems.OfWork(question, (question.Piece.Project?.OwnReading.Chords ?? []).Select(chord =>
        new PlacedItem(question.Piece.BarsOf(chord.Span), json =>
        {
            JsonBars.WriteAddress(json, question.Piece, chord.Span);
            json.WriteString("chord", chord.Symbol);
        })));
}

/// <summary>The labels the musician put on places.</summary>
internal sealed class LabelsPart() : ContextPart("labels", ContextLayer.Musician, ConsentItem.Work,
    "The musician's own words on places, such as the technique a place needs from them.")
{
    protected override PartItems Of(ContextQuestion question) => PartItems.OfWork(question, (question.Piece.Project?.Labels ?? []).Select(label =>
        Placed(question.Piece, label.Span, label.Name)));

    /// <summary>The musician's words on a place: its bars, its address where it starts or ends inside one, and the "text".</summary>
    internal static PlacedItem Placed(AssistantPiece piece, TickSpan span, string text) => new(piece.BarsOf(span), json =>
    {
        JsonBars.WriteAddress(json, piece, span);
        json.WriteString("text", text);
    });
}

/// <summary>The musician's bookmarks.</summary>
internal sealed class BookmarksPart() : ContextPart("bookmarks", ContextLayer.Musician, ConsentItem.Work,
    "The musician's bookmarks: places of the piece with the titles they gave.")
{
    protected override PartItems Of(ContextQuestion question) => PartItems.OfWork(question, (question.Piece.Project?.Bookmarks ?? [])
        .Where(static bookmark => bookmark.CategoryId != BookmarkCategory.PiecesId)
        .OrderBy(static bookmark => bookmark.Span.Onset)
        .Select(bookmark => LabelsPart.Placed(question.Piece, bookmark.Span, bookmark.Title)));
}

/// <summary>The fingers the musician wrote over the notes the question gives.</summary>
internal sealed class FingersPart() : ContextPart("fingers", ContextLayer.Musician, ConsentItem.Work,
    "The fingers (1 to 5) the musician wrote over notes given in the notes layer, by address; \"left\" counts those over notes not given.")
{
    protected override PartItems Of(ContextQuestion question)
    {
        AssistantPiece piece = question.Piece;
        var notes = piece.Notes.ToDictionary(static note => note.Id, StringComparer.Ordinal);
        return PartItems.OfNotes(question, (piece.Project?.Marks.Fingering ?? [])
            .Where(finger => notes.ContainsKey(finger.NoteId))
            .Select(finger => (finger.Finger, Note: notes[finger.NoteId]))
            .OrderBy(static finger => finger.Note.Span.Onset).ThenBy(static finger => finger.Note.Pitch.MidiNumber)
            .Select(finger => new PlacedItem(CorrectionsPart.BarOf(piece, finger.Note.Span), json =>
            {
                json.WriteString("note", piece.Addresses.TextOf(finger.Note.Id));
                json.WriteNumber("finger", finger.Finger);
            })));
    }
}

/// <summary>The notes the musician corrected among those the question gives, as the corrections are laid now: none while they are off, nor one that does not fit.</summary>
internal sealed class CorrectionsPart() : ContextPart("corrections", ContextLayer.Musician, ConsentItem.PlaceNotes,
    "What the musician corrected in the notes the notes layer gives, which already has the corrections: \"note\" is the address now, \"was\" the pitch before; a note added has no \"was\", a note removed no \"note\". \"left\" counts corrections of notes not given.")
{
    protected override PartItems Of(ContextQuestion question)
    {
        AssistantPiece piece = question.Piece;
        return PartItems.OfNotes(question, (piece.Project is { } project && piece.Edits is { } laid ? laid.Laid(project.Edits) : [])
            .GroupBy(static edit => edit.NoteId, StringComparer.Ordinal)
            .Select(static edits => (Id: edits.Key, Was: edits.First().Before, Now: edits.Last().After))
            .Where(static edit => edit.Was is not null || edit.Now is not null)
            .Select(edit => new PlacedItem(BarOf(piece, (edit.Now ?? edit.Was)!.Value.Span), json =>
            {
                if (edit.Now is not null && piece.Addresses.TextOf(edit.Id) is { } address)
                {
                    json.WriteString("note", address);
                }

                if (edit.Was is { } was)
                {
                    json.WriteString("was", was.Pitch.ToString());
                }
            })));
    }

    /// <summary>The bar a note starts in: where its address is.</summary>
    internal static (int From, int To) BarOf(AssistantPiece piece, TickSpan note)
    {
        int bar = piece.Meter.BarAt(note.Onset).Number;
        return (bar, bar);
    }
}

/// <summary>The musician's observations about music, common to all their pieces: whole, the latest first, while they fit; none is cut short.</summary>
internal sealed class ObservationsPart() : ContextPart("observations", ContextLayer.Musician, ConsentItem.Observations,
    "The musician's own observations about music, common to all their pieces, each with the day it was written, the latest first: their words, never a fact. None: they have written none, or the app cannot read them now.")
{
    /// <summary>The most characters the observations told have together: some hundred of a sentence or two, a small share of what a turn takes.</summary>
    public const int MostCharacters = 10_000;

    protected override PartItems Of(ContextQuestion question)
    {
        List<Action<Utf8JsonWriter>> told = [];
        int characters = 0, left = 0;
        foreach (OwnObservation observation in question.Observations.Latest)
        {
            if (told.Count == PartItems.Most || characters + observation.Text.Length > MostCharacters)
            {
                left++;
                continue;
            }

            characters += observation.Text.Length;
            told.Add(json =>
            {
                json.WriteStartObject();
                json.WriteString("written", observation.CreatedAt.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture));
                json.WriteString("text", observation.Text);
                json.WriteEndObject();
            });
        }

        return new(told, left);
    }
}