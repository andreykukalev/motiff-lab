using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Guitar;
using MotiffLab.MusicCore.Import.Transcription;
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
    /// "display" "both" (the default), "notes" or "tab"; "title" and "bars" as <c>notation</c> takes them. Which levels,
    /// capo and strategy the player may ask for is the app's to check against the account (Pro), not music-core's.
    /// </summary>
    private string GuitarView(Request request)
    {
        GuitarRequest asked = GuitarAsked(request);
        GuitarDisplay display = request.Enum<GuitarDisplay>("display") ?? GuitarDisplay.Both;
        string title = request.Text("title") ?? Path.GetFileNameWithoutExtension(Piece.FileName);
        BarRange? bars = ExcerptOf(request);
        MusicalKey key = PieceDna.OpeningKey(Notes, Piece.Meter, Piece.Keys, Piece.End)?.Key ?? MusicalKey.CMajor;
        GuitarVersion version = GuitarVersion.Of(Notes, Piece.Meter, key, asked);
        GeneratedNotation notation = version.Notation(Piece.Meter, NotationKeys(Transcribed.IsHeard(Piece)), Piece.End, display, title, bars);
        return Answer.Write(json => GuitarAnswer.Write(json, version, notation, display, Piece.Meter, Words));
    }

    /// <summary>The guitar version "level", "capo" and "strategy" ask for, as <c>guitar.view</c> reads them (also <c>drafts.newGuitar</c>).</summary>
    internal static GuitarRequest GuitarAsked(Request request) => new(
        request.Enum<GuitarLevel>("level") ?? GuitarLevel.Melody,
        CapoOf(request),
        request.Enum<FingeringStrategy>("strategy") ?? FingeringStrategy.Comfortable);

    /// <summary>The capo asked for: a fret, or null for "auto" or none.</summary>
    private static int? CapoOf(Request request) => request.Element("capo") switch
    {
        null => null,
        { ValueKind: JsonValueKind.String } text when text.GetString() == "auto" => null,
        { ValueKind: JsonValueKind.Number } number when number.TryGetInt32(out int fret) && fret is >= 0 and <= GuitarInstrument.MaxCapo => fret,
        _ => throw FacadeException.BadRequest($"\"capo\" is a fret from 0 to {GuitarInstrument.MaxCapo}, or \"auto\"."),
    };
}