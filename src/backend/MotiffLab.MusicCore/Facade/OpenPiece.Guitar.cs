using System.Text.Json;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Guitar;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Facade;

/// <summary>The guitar version of the piece (decision record 0038; version 1.9, я-1, within contract 17, a call added).</summary>
internal sealed partial class OpenPiece
{
    /// <summary>
    /// <c>guitar.view</c>: the piece's guitar version, worked out from its notes and never saved. "level" is "melody" (the
    /// default), "melodyAndBass" or "melodyAndChords"; "capo" a fret from 0 to <see cref="GuitarInstrument.MaxCapo"/> or
    /// "auto" (the default: chosen at «Мелодия и аккорды», none otherwise); "strategy" "comfortable" (the default) or "low";
    /// "display" "both" (the default), "notes" or "tab"; "title" and "bars" as <c>notation</c> takes them; "semitones"
    /// (version 1.10) the version of the piece in another key (<see cref="InKey"/>), its capo «авто» chosen again; "fingers"
    /// (version 1.10) true to write the left hand's fingers in the notation (<see cref="FingersAsked"/>). Which levels,
    /// capo and strategy the player may ask for is the app's to check against the account (Pro), not music-core's.
    /// </summary>
    private string GuitarView(Request request)
    {
        KeyView view = InKey(request);
        GuitarVersion version = GuitarVersionOf(request, view);
        GuitarDisplay display = request.Enum<GuitarDisplay>("display") ?? GuitarDisplay.Both;
        string title = request.Text("title") ?? Path.GetFileNameWithoutExtension(Piece.FileName);
        BarRange? bars = NotationRequest.ExcerptOf(request, Piece.Meter, Piece.End, () => Selection.Required().Span);
        GuitarFingering fingering = version.Fingering();
        bool fingers = FingersAsked(request);
        GeneratedNotation notation = version.Notation(Piece.Meter, view.Written, Piece.End, display, title, bars, view.Spelling, fingers ? fingering : null, RepeatSigns.Of(Piece));
        return Answer.Write(json => GuitarAnswer.Write(json, version, fingering, fingers, notation, display, Piece.Meter, Words));
    }

    /// <summary>
    /// "fingers" (version 1.10, <c>guitar.view</c> and <c>drafts.guitar</c>): true writes the left hand's fingers by the notes
    /// on the staff and in the tablature, as the app's, and adds where the hand moves to the facts; false, the default, neither.
    /// </summary>
    internal static bool FingersAsked(Request request) => request.Bool("fingers") ?? false;

    /// <summary>The guitar version "level", "capo" and "strategy" ask for, as <c>guitar.view</c> reads them (also <c>drafts.newGuitar</c>).</summary>
    internal static GuitarRequest GuitarAsked(Request request) => new(
        request.Enum<GuitarLevel>("level") ?? GuitarLevel.Melody,
        CapoOf(request),
        request.Enum<FingeringStrategy>("strategy") ?? FingeringStrategy.Comfortable);

    /// <summary>
    /// The guitar version's notes as the guitar plays them, for <c>playback</c> with "of": "guitar" (version 1.9, и-1, within
    /// contract 17): "level", "capo", "strategy" and "semitones" as <c>guitar.view</c> takes them, so what sounds is what the
    /// view shows; "voice" ("melody" or "bass") only that line, "all" or none both.
    /// </summary>
    private IEnumerable<Note> GuitarNotes(Request request, KeyView view)
    {
        GuitarVoice? voice = request.Text("voice") switch
        {
            null or "all" => null,
            "melody" => GuitarVoice.Melody,
            "bass" => GuitarVoice.Bass,
            _ => throw FacadeException.BadRequest("\"voice\" is \"all\", \"melody\" or \"bass\"."),
        };
        return GuitarVersionOf(request, view).Notes.Where(note => voice is null || note.Line.Voice == voice).Select(static note => note.Note);
    }

    /// <summary>The guitar version the request's "level", "capo" and "strategy" ask for, of the piece's notes in the key of <paramref name="view"/>.</summary>
    private GuitarVersion GuitarVersionOf(Request request, KeyView view) => GuitarVersion.Of(view.Notes, Piece.Meter, view.Keys, Piece.End, GuitarAsked(request));

    /// <summary>The capo asked for: a fret, or null for "auto" or none.</summary>
    private static int? CapoOf(Request request) => request.Element("capo") switch
    {
        null => null,
        { ValueKind: JsonValueKind.String } text when text.GetString() == "auto" => null,
        { ValueKind: JsonValueKind.Number } number when number.TryGetInt32(out int fret) && fret is >= 0 and <= GuitarInstrument.MaxCapo => fret,
        _ => throw FacadeException.BadRequest($"\"capo\" is a fret from 0 to {GuitarInstrument.MaxCapo}, or \"auto\"."),
    };
}