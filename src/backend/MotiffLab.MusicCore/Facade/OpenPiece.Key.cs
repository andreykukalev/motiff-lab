using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The piece's notes as a call shows and plays them (version 1.10, «Другая тональность», decision record 0027 section 10):
/// moved by <paramref name="Semitones"/> through <see cref="Transposition.By"/>, their ids, times, hands and provenance
/// unchanged, with the key signatures the source states (<paramref name="Keys"/>) and those the score writes
/// (<paramref name="Written"/>) moved alike, and how the moved notes are written (<paramref name="Spelling"/>, null when
/// nothing moved). Worked out per call and never saved, as the guitar version is (0038).
/// </summary>
internal sealed record KeyView(int Semitones, IReadOnlyList<Note> Notes, IReadOnlyList<KeySignature> Keys, IReadOnlyList<KeyChange> Written, TransposedSpelling? Spelling)
{
    /// <summary>Other notes the call shows or plays with the piece's (a variation, an ossia, another version), moved as far.</summary>
    public IEnumerable<Note> Moved(IEnumerable<Note> notes) => Transposition.Moved(notes, Semitones);
}

/// <summary>The piece in another key (version 1.10, within contract 17: "semitones" added to the calls that show or play the Notes).</summary>
internal sealed partial class OpenPiece
{
    /// <summary>The farthest the notes move either way: an octave.</summary>
    public const int MaxSemitones = 12;

    /// <summary>
    /// How a draft opened to be shown writes the notes its places moved (<see cref="Projects.Drafts.DraftMusic.Spelling"/>);
    /// null for anything else.
    /// </summary>
    internal TransposedSpelling? ShownSpelling { get; private set; }

    /// <summary>"semitones": how far the notes move, −12 to 12, 0 (as written) when not sent; anything else is a bad request.</summary>
    internal static int SemitonesOf(Request request) => request.Element("semitones") switch
    {
        null => 0,
        { ValueKind: JsonValueKind.Number } number when number.TryGetInt32(out int semitones) && Math.Abs(semitones) <= MaxSemitones => semitones,
        _ => throw FacadeException.BadRequest($"\"semitones\" is a whole number from −{MaxSemitones} to {MaxSemitones}: how far the notes move, 0 as written."),
    };

    /// <summary>The piece's notes in the key the request's "semitones" asks for (<see cref="KeyView"/>).</summary>
    private KeyView InKey(Request request)
    {
        int semitones = SemitonesOf(request);
        IReadOnlyList<KeyChange> written = [.. NotationKeys(Transcribed.IsHeard(Piece))];
        if (semitones == 0)
        {
            return new KeyView(0, Notes, Piece.Keys, written, ShownSpelling);
        }

        if (ShownSpelling is not null)
        {
            throw FacadeException.Unavailable(Words.T(
                "A draft keeps its own key: move a place of it with its own transposition.",
                "У черновика своя тональность: переносите его место своим шагом."));
        }

        TransposedPiece moved = Transposition.By(Notes, written, semitones);
        KeySignature[] keys = [.. Piece.Keys.Select(key => key with { Fifths = Transposition.Moved(key.Fifths, semitones) })];
        return new KeyView(semitones, moved.Notes, keys, moved.Keys, moved.Spelling);
    }

    /// <summary>
    /// The key the piece is written in: the key it opens in (<see cref="PieceDna.OpeningKey"/>) where its source states a key
    /// signature; null where it states none, so no key is made up.
    /// </summary>
    private DnaKey? WrittenKey => Piece.Keys.Count == 0 ? null : PieceDna.OpeningKey(Notes, Piece.Meter, Piece.Keys, Piece.End);

    /// <summary>The key the piece is in once moved by <paramref name="semitones"/>; null where the piece states no key.</summary>
    internal MusicalKey? KeyMovedBy(int semitones) =>
        WrittenKey?.Key is { } key ? new MusicalKey(Transposition.Moved(key.Fifths, semitones), key.Mode) : null;

    /// <summary>
    /// notation's "key" (version 1.10): {"semitones"; "original" and "shown", each {"fifths", "mode", "name"} with the
    /// original's "inferred" (its mode read from the notes), both null where the piece states no key; "written", the line
    /// «Пьеса написана в ля миноре», "The piece is written in A minor", or that it states no key; "circle", the twelve keys
    /// of the original's mode by their fifths, each {"fifths", "name", "semitones"}: the move from the original the nearer
    /// way (<see cref="Transposition.Semitones"/>), so a tap on the circle sends it as it is; empty with no key}.
    /// </summary>
    private void KeyAnswer(Utf8JsonWriter json, int semitones)
    {
        DnaKey? original = WrittenKey;
        json.WriteStartObject("key");
        json.WriteNumber("semitones", semitones);
        Key(json, "original", original?.Key, original?.Inferred);
        Key(json, "shown", KeyMovedBy(semitones), null);
        json.WriteString("written", original is { Key: var key }
            ? Words.T($"The piece is written {key.InKeyIn(Words)}", $"Пьеса написана {key.InKeyIn(Words)}")
            : Words.T("The piece states no key", "Тональность в пьесе не указана"));
        json.WriteStartArray("circle");
        if (original?.Key is { } from)
        {
            foreach ((MusicalKey each, int by) in Enumerable.Range(-6, MaxSemitones)
                .Select(by => (new MusicalKey(Transposition.Moved(from.Fifths, by), from.Mode), by))
                .OrderBy(static moved => moved.Item1.Fifths))
            {
                json.WriteStartObject();
                json.WriteNumber("fifths", each.Fifths);
                json.WriteString("name", each.NameIn(Words));
                json.WriteNumber("semitones", by);
                json.WriteEndObject();
            }
        }

        json.WriteEndArray();
        json.WriteEndObject();
    }

    private void Key(Utf8JsonWriter json, string name, MusicalKey? key, bool? inferred)
    {
        if (key is not { } named)
        {
            json.WriteNull(name);
            return;
        }

        json.WriteStartObject(name);
        json.WriteNumber("fifths", named.Fifths);
        json.WriteString("mode", JsonWrite.Name(named.Mode));
        json.WriteString("name", named.NameIn(Words));
        if (inferred is { } fromNotes)
        {
            json.WriteBoolean("inferred", fromNotes);
        }

        json.WriteEndObject();
    }
}