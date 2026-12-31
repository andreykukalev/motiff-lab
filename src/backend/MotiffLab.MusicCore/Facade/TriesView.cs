using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>
/// The piece as the musician reads and hears it with the tries that stand in it (brief 4.10.24, <see cref="StandingTries"/>):
/// what its notation, its sound, the falling notes and the names of its notes are of. Analysis reads the written notes
/// (<see cref="OpenPiece.Notes"/>).
/// </summary>
internal static class TriesView
{
    /// <summary>The tries that stand in the <paramref name="piece"/>; none in notes or a draft opened only to be shown.</summary>
    public static IReadOnlyList<StandingTry> Standing(OpenPiece piece) =>
        piece.ReadOnly ? [] : StandingTries.Of(piece.Project, () => SourceMusic.OfPiece(piece.Piece, piece.Notes));

    /// <summary>The notes in the key the request asks for, with the tries; with "written": true, what is written alone.</summary>
    public static KeyView Shown(OpenPiece piece, Request request)
    {
        KeyView view = piece.InKey(request);
        IReadOnlyList<StandingTry> standing = request.Bool("written") == true ? [] : Standing(piece);
        return standing.Count == 0 ? view
            : Over(piece.Notes, [.. OpenPiece.NotationKeys(Transcribed.IsHeard(piece.Piece), piece.Piece.Keys, piece.Notes)], view, standing, piece.Piece.End);
    }

    /// <summary>The piece's notes, not moved, with the tries in the place of what they took.</summary>
    public static IReadOnlyList<Note> Notes(OpenPiece piece) => Standing(piece) is { Count: > 0 } standing ? StandingTries.Over(piece.Notes, standing) : piece.Notes;

    /// <summary>The notes of the <paramref name="selection"/> as the score shows it.</summary>
    public static Note[] Chosen(OpenPiece piece, MotifSelection selection) => MotifAnalyzer.Chosen(Notes(piece), Selected(piece, selection));

    /// <summary>
    /// The <paramref name="selection"/> with the notes the score shows in it. A passage has all that begin there, those a try only
    /// adds too; of notes picked one by one, those a try took are the ones of the same hands it has there.
    /// </summary>
    public static MotifSelection Selected(OpenPiece piece, MotifSelection selection)
    {
        if (Standing(piece) is not { Count: > 0 } standing)
        {
            return selection;
        }

        IReadOnlyList<Note> shown = StandingTries.Over(piece.Notes, standing);
        HashSet<string> chosen = [.. selection.NoteIds];
        bool There(Note note) => selection.Span.Contains(note.Span.Onset) && selection.Filter.Matches(note);
        if (piece.Notes.Where(There).All(note => chosen.Contains(note.Id)))
        {
            return selection with { NoteIds = [.. shown.Where(note => chosen.Contains(note.Id) || There(note)).Select(static note => note.Id)] };
        }

        HashSet<string> kept = [.. shown.Select(static note => note.Id)];
        HashSet<string> written = [.. piece.Notes.Select(static note => note.Id)];
        HashSet<Hand?> hands = [.. piece.Notes.Where(note => chosen.Contains(note.Id) && !kept.Contains(note.Id)).Select(static note => note.Hand?.Value)];
        return selection with
        {
            NoteIds = [.. shown.Where(note => chosen.Contains(note.Id) || (!written.Contains(note.Id) && There(note) && hands.Contains(note.Hand?.Value)))
                .Select(static note => note.Id)],
        };
    }

    /// <summary>
    /// <paramref name="view"/> with the tries: their notes in the place of those written, moved as far, and over a try in another
    /// key its key signature, with the piece's back after it. A try of one hand keeps the signature both hands have.
    /// </summary>
    /// <param name="notes">The piece's notes as written, not moved.</param>
    /// <param name="keys">The key signatures the piece is written in, not moved.</param>
    /// <param name="end">Where the piece ends: no signature is written back there.</param>
    private static KeyView Over(IReadOnlyList<Note> notes, IReadOnlyList<KeyChange> keys, KeyView view, IReadOnlyList<StandingTry> tries, Tick end)
    {
        KeyView shown = view with { Notes = [.. view.Moved(StandingTries.Over(notes, tries))] };
        IReadOnlyList<Section> spelled = Spelled(keys, view);
        foreach (StandingTry standing in tries.Where(static standing => standing.Part == DraftPart.All))
        {
            IReadOnlyList<(Tick At, int Original, int Written, int Semitones)> moved = DraftTries.Moved(standing.Draft, standing.Place, standing.Row.Id);
            if (moved.Count == 0)
            {
                continue;
            }

            long start = standing.Span.Onset.Value;
            TickSpan span = standing.Span;
            bool back = span.End < end;
            spelled = Laid(spelled, static section => section.At, span, [
                .. moved.Select(section => new Section(section.At.Offset(start), section.Original, Transposition.Moved(section.Written, view.Semitones), section.Semitones + view.Semitones)),
                .. back ? [(InForce(spelled, static section => section.At, span.End) ?? new Section(span.End, 0, 0, view.Semitones)) with { At = span.End }] : Array.Empty<Section>()]);
            if (standing.Row.Music.Keys is { Count: > 0 } own)
            {
                KeySignature[] signatures = [
                    .. own.Select(key => key with { At = key.At.Offset(start), Fifths = Transposition.Moved(key.Fifths, view.Semitones) }),
                    .. back ? [(KeySignature.InForce(shown.Keys, span.End) ?? new KeySignature(span.End, 0, null)) with { At = span.End }] : Array.Empty<KeySignature>()];
                shown = shown with
                {
                    Keys = Laid(shown.Keys, static key => key.At, span, signatures),
                    Written = Laid(shown.Written, static key => key.At, span, [.. signatures.Select(static key => key.Written)]),
                };
            }
        }

        return spelled.All(static section => section.Semitones == 0)
            ? shown
            : shown with { Spelling = Transposition.Spelling(spelled.Select(static section => (section.At, section.Original, section.Written, section.Semitones))) };
    }

    /// <summary>How the piece's own notes are written in the key of <paramref name="view"/>.</summary>
    private static IReadOnlyList<Section> Spelled(IReadOnlyList<KeyChange> keys, KeyView view)
    {
        int? Fifths(IReadOnlyList<KeyChange> written, Tick at) => written.Where(key => key.At <= at).Select(static key => (int?)key.Fifths).LastOrDefault();
        int unstated = Transposition.Moved(0, view.Semitones);
        return [.. keys.Select(static key => key.At).Prepend(Tick.Zero).Distinct().Order()
            .Select(at => new Section(at, Fifths(keys, at) ?? 0, Fifths(view.Written, at) ?? unstated, view.Semitones))];
    }

    private static T? InForce<T>(IReadOnlyList<T> along, Func<T, Tick> at, Tick tick) => along.LastOrDefault(each => at(each) <= tick);

    /// <summary>What holds until the next (<paramref name="along"/>, in time order) with <paramref name="over"/> in the place of what begins in <paramref name="span"/> or at its end.</summary>
    private static IReadOnlyList<T> Laid<T>(IReadOnlyList<T> along, Func<T, Tick> at, TickSpan span, IReadOnlyList<T> over) =>
        [.. along.Where(each => at(each) < span.Onset), .. over, .. along.Where(each => at(each) > span.End)];

    private sealed record Section(Tick At, int Original, int Written, int Semitones);
}