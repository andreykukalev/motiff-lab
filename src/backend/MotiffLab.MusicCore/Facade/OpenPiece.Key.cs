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

    /// <summary>Whether they are others than <paramref name="notes"/>, the piece's as written.</summary>
    public bool AreNot(IReadOnlyList<Note> notes) => !Notes.SequenceEqual(notes);

    /// <summary>The musician's own reading, moved as far, its chords on the letters the notes are written on.</summary>
    public OwnReading Moved(OwnReading own) => own.Moved(Semitones, Spelling);

    /// <summary>A chord of the musician's in the key shown.</summary>
    public OwnChord Moved(OwnChord chord) => chord.Moved(Semitones, LettersAt(chord));

    /// <summary>A chord they set in the key shown, in the piece's own, which keeps it.</summary>
    public OwnChord Back(OwnChord chord) => chord.Moved(-Semitones, -LettersAt(chord));

    private int LettersAt(OwnChord chord) => Spelling?.LettersAt(chord.Span.Onset) ?? 0;
}

/// <summary>The piece in another key (version 1.10, within contract 17: "semitones" added to the calls that show or play the Notes).</summary>
internal sealed partial class OpenPiece
{
    /// <summary>The farthest the notes move either way: an octave.</summary>
    public const int MaxSemitones = 12;

    /// <summary>The keys of one mode on the circle of fifths, each a semitone from the next.</summary>
    private const int KeysOnTheCircle = 12;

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
    internal KeyView InKey(Request request) => InKey(SemitonesOf(request));

    internal KeyView InKey(int semitones)
    {
        IReadOnlyList<KeyChange> written = [.. NotationKeys(Transcribed.IsHeard(Piece))];
        if (semitones == 0)
        {
            return new KeyView(0, Notes, Piece.Keys, written, ShownSpelling);
        }

        if (ShownFrom is { Draft: true })
        {
            throw FacadeException.Unavailable(Words.T(
                "A draft keeps its own key: move a place of it with its own transposition.",
                "У черновика своя тональность: переносите его место своим шагом."));
        }

        TransposedPiece moved = Transposition.By(Notes, Piece.Keys, semitones, Transcribed.IsHeard(Piece));
        KeySignature[] keys = [.. Piece.Keys.Select(key => key with { Fifths = Transposition.Moved(key.Fifths, semitones) })];
        return new KeyView(semitones, moved.Notes, keys, moved.Keys, moved.Spelling);
    }

    /// <summary>
    /// The key the score is written in, as the page shows it: the key the piece opens in (<see cref="PieceDna.OpeningKey"/>)
    /// where its source states a key signature (<c>Inferred</c> where the mode is read from the notes); for notes heard with
    /// none, the key the app worked out and the notation writes (<see cref="MusicalKey.WorkedOut"/>, <c>WorkedOut</c>); null where
    /// the score writes no key signature, so no key is named the page does not show.
    /// </summary>
    private (MusicalKey Key, bool Inferred, bool WorkedOut)? WrittenKey =>
        Piece.Keys.Count > 0
            ? PieceDna.OpeningKey(Notes, Piece.Meter, Piece.Keys, Piece.End) is { } opening ? (opening.Key, opening.Inferred, false) : null
            : MusicalKey.WorkedOut(Transcribed.IsHeard(Piece), Piece.Keys, Notes) is { } heard ? (heard, true, true) : null;

    /// <summary>
    /// The key a draft of the piece moved by <paramref name="semitones"/> is named by: the one its source states, moved; null
    /// for a key the app worked out, which the draft's page does not show, so the draft is named by its semitones.
    /// </summary>
    internal MusicalKey? StatedKeyMovedBy(int semitones) => WrittenKey is { WorkedOut: false, Key: var key } ? Moved(key, semitones) : null;

    private static MusicalKey Moved(MusicalKey key, int semitones) => new(Transposition.Moved(key.Fifths, semitones), key.Mode);

    /// <summary>
    /// The <paramref name="original"/> key as the page writes it once the notes move by <paramref name="semitones"/>: a key
    /// stated, moved (<see cref="Moved(MusicalKey, int)"/>); a key worked out, worked out again for the notes moved
    /// (<paramref name="moved"/> where the caller has them), as <see cref="Transposition.WrittenIn"/> writes them.
    /// </summary>
    private MusicalKey MovedBy((MusicalKey Key, bool Inferred, bool WorkedOut) original, int semitones, IReadOnlyList<Note>? moved = null) =>
        original.WorkedOut
            ? MusicalKey.OfHeard(moved ?? [.. Transposition.Moved(Notes, semitones)]) ?? Moved(original.Key, semitones)
            : Moved(original.Key, semitones);

    /// <summary>
    /// notation's "key" (version 1.10): {"semitones"; "original" and "shown", each {"fifths", "mode", "name"} with the
    /// original's "inferred" (its mode read from the notes, or the whole key worked out by the app for notes heard with no
    /// key stated), both null where the score writes no key signature; "written", the line «Пьеса написана в ля миноре»,
    /// "The piece is written in A minor", «Тональность определена приложением: ля минор» for a key worked out, or that the
    /// piece states no key; "circle", the twelve keys
    /// of the original's mode by their fifths, each {"fifths", "name", "semitones"}: the move from the original the nearer
    /// way (<see cref="Transposition.Semitones"/>), so a tap on the circle sends it as it is; empty with no key}.
    /// </summary>
    private void KeyAnswer(Utf8JsonWriter json, KeyView view)
    {
        (MusicalKey Key, bool Inferred, bool WorkedOut)? original = WrittenKey;
        json.WriteStartObject("key");
        json.WriteNumber("semitones", view.Semitones);
        Key(json, "original", original?.Key, original?.Inferred);
        Key(json, "shown", original is { } from ? MovedBy(from, view.Semitones, view.Notes) : null, null);
        json.WriteString("written", original switch
        {
            { WorkedOut: true, Key: var key } => Words.T($"Key worked out by the app: {key.NameIn(Words)}", $"Тональность определена приложением: {key.NameIn(Words)}"),
            { Key: var key } => Words.T($"The piece is written {key.InKeyIn(Words)}", $"Пьеса написана {key.InKeyIn(Words)}"),
            null => Words.T("The piece states no key", "Тональность в пьесе не указана"),
        });
        json.WriteStartArray("circle");
        if (original is not null)
        {
            foreach ((MusicalKey each, int by) in Enumerable.Range(-KeysOnTheCircle / 2, KeysOnTheCircle)
                .Select(by => (MovedBy(original.Value, by), by))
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