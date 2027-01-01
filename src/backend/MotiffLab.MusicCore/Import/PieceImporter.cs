using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import.Midi;
using MotiffLab.MusicCore.Import.MusicXml;
using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Import;

/// <summary>
/// The import step of N2: recognises a dropped or picked file by its content, runs the matching
/// importer, and gives either the piece with its report or a plain reason and a tip (S1-I1, S1-I8).
/// </summary>
/// <remarks>
/// <para>
/// The content decides the format, not the file name, so a renamed PDF, image or recording gets a
/// reason that names what it is. The name only routes bytes that look like neither MIDI nor XML to
/// the importer it claims, so that importer can say what is wrong with them.
/// </para>
/// <para>
/// The import is pure and deterministic: the same name and bytes give the same result.
/// </para>
/// </remarks>
public static class PieceImporter
{
    /// <summary>The Stage 1 file size limit (S1-I1), the same for every format.</summary>
    public const int MaxFileBytes = MidiImporter.MaxFileBytes;

    /// <summary>The extensions the file picker offers.</summary>
    public const string AcceptedExtensions = ".mid,.midi,.musicxml,.mxl,.xml";

    private static string NotationTip(Words w) => w.Say("import.pieceImporter.motiffLabReadsMidiAnd");

    private static string MidiDamagedTip(Words w) => w.Say("import.pieceImporter.exportTheMidiFileAgain");

    private static string MusicXmlTip(Words w) => w.Say("import.pieceImporter.openTheScoreInA");

    private static readonly byte[] s_png = [0x89, 0x50, 0x4E, 0x47];
    private static readonly byte[] s_jpeg = [0xFF, 0xD8, 0xFF];
    private static readonly byte[] s_utf8Bom = [0xEF, 0xBB, 0xBF];
    private static readonly byte[] s_utf16LittleEndianBom = [0xFF, 0xFE];
    private static readonly byte[] s_utf16BigEndianBom = [0xFE, 0xFF];

    /// <summary>A rejection for a file that is too large, so the caller need not read it first.</summary>
    public static ImportRejection? CheckSize(long bytes) => bytes switch
    {
        0 => Rejection(ImportRejectionReason.Empty),
        > MaxFileBytes => Rejection(ImportRejectionReason.TooLarge),
        _ => null,
    };

    public static PieceImportResult Import(string fileName, ReadOnlySpan<byte> data)
    {
        if (CheckSize(data.Length) is { } rejection)
        {
            return new(null, rejection);
        }

        SourceFormat? format = Recognise(fileName, data, out ImportRejectionReason? notMusic);
        if (format is null)
        {
            return new(null, Rejection(notMusic ?? ImportRejectionReason.NotMusic));
        }

        bool midiHeader = data.StartsWith("MThd"u8);
        try
        {
            ImportedPiece piece = format == SourceFormat.Midi ? FromMidi(fileName, data) : FromMusicXml(fileName, data);
            return piece.Notes.Count == 0
                ? new(null, Rejection(ImportRejectionReason.NoNotes))
                : new(piece, null);
        }
        catch (MidiImportException exception)
        {
            return new(null, exception.Failure switch
            {
                MidiImportFailure.NotMidi when midiHeader => new(
                    ImportRejectionReason.Damaged,
                    static w => w.Say("import.pieceImporter.thisMidiFileBreaksOff"),
                    MidiDamagedTip),
                MidiImportFailure.NotMidi => Rejection(ImportRejectionReason.NotMusic, exception.Message),
                MidiImportFailure.Unsupported => new(
                    ImportRejectionReason.Unsupported,
                    w => w.Say("import.pieceImporter.unsupportedMidi", ("reason", exception.Message)),
                    static w => w.Say("import.pieceImporter.exportThePieceAgainAs")),
                MidiImportFailure.TooLarge => Rejection(ImportRejectionReason.TooLarge),
                _ => new(
                    ImportRejectionReason.Damaged,
                    w => w.Say("import.pieceImporter.damagedMidi", ("reason", exception.Message)),
                    MidiDamagedTip),
            });
        }
        catch (MusicXmlImportException exception)
        {
            return new(null, exception.Failure switch
            {
                MusicXmlImportFailure.NotMusicXml => Rejection(ImportRejectionReason.NotMusic, exception.Message),
                MusicXmlImportFailure.Unsupported => new(
                    ImportRejectionReason.Unsupported,
                    exception.Said ?? (w => w.Say("import.pieceImporter.unsupportedMusicXml", ("reason", exception.Message))),
                    MusicXmlTip),
                MusicXmlImportFailure.TooLarge => Rejection(ImportRejectionReason.TooLarge),
                _ => new(
                    ImportRejectionReason.Damaged,
                    exception.Said ?? (w => w.Say("import.pieceImporter.damagedMusicXml", ("reason", exception.Message))),
                    MusicXmlTip),
            });
        }
    }

    /// <summary>MIDI or MusicXML by content, then by name; otherwise null with what the file looks like.</summary>
    private static SourceFormat? Recognise(string fileName, ReadOnlySpan<byte> data, out ImportRejectionReason? notMusic)
    {
        notMusic = null;
        if (data.StartsWith("MThd"u8) || (data.StartsWith("RIFF"u8) && data.Length >= 12 && data[8..12].SequenceEqual("RMID"u8)))
        {
            return SourceFormat.Midi;
        }

        if (data.StartsWith("PK\u0003\u0004"u8) || LooksLikeXml(data))
        {
            return SourceFormat.MusicXml;
        }

        notMusic = Sniff(data);
        if (notMusic is not null)
        {
            return null;
        }

        string extension = Path.GetExtension(fileName).ToLowerInvariant();
        return extension switch
        {
            ".mid" or ".midi" => SourceFormat.Midi,
            ".musicxml" or ".mxl" or ".xml" => SourceFormat.MusicXml,
            _ => null,
        };
    }

    /// <summary>Common files that are not notation, by their signatures.</summary>
    private static ImportRejectionReason? Sniff(ReadOnlySpan<byte> data)
    {
        if (data.StartsWith("%PDF"u8))
        {
            return ImportRejectionReason.Pdf;
        }

        bool riff = data.StartsWith("RIFF"u8) && data.Length >= 12;
        if (data.StartsWith(s_png)
            || data.StartsWith(s_jpeg)
            || data.StartsWith("GIF8"u8)
            || data.StartsWith("II*\0"u8)
            || data.StartsWith("MM\0*"u8)
            || (riff && data[8..12].SequenceEqual("WEBP"u8))
            || (data.Length >= 12 && data[4..8].SequenceEqual("ftyp"u8) && (data[8..12].SequenceEqual("heic"u8) || data[8..12].SequenceEqual("avif"u8))))
        {
            return ImportRejectionReason.Image;
        }

        if (data.StartsWith("ID3"u8)
            || (data.Length >= 2 && data[0] == 0xFF && (data[1] & 0xE0) == 0xE0)
            || (riff && data[8..12].SequenceEqual("WAVE"u8))
            || data.StartsWith("fLaC"u8)
            || data.StartsWith("OggS"u8)
            || (data.Length >= 8 && data[4..8].SequenceEqual("ftyp"u8)))
        {
            return ImportRejectionReason.Audio;
        }

        return null;
    }

    /// <summary>True when the first non-blank character, after any byte order mark, is '&lt;'.</summary>
    private static bool LooksLikeXml(ReadOnlySpan<byte> data)
    {
        if (data.StartsWith(s_utf8Bom))
        {
            data = data[3..];
        }
        else if (data.StartsWith(s_utf16LittleEndianBom) || data.StartsWith(s_utf16BigEndianBom))
        {
            return true;
        }

        foreach (byte b in data)
        {
            if (b is (byte)' ' or (byte)'\t' or (byte)'\r' or (byte)'\n')
            {
                continue;
            }

            return b == (byte)'<';
        }

        return false;
    }

    private static ImportedPiece FromMidi(string fileName, ReadOnlySpan<byte> data)
    {
        MidiImport import = MidiImporter.Import(data);
        var tracks = import.Tracks
            .Where(track => track.NoteCount > 0)
            .Select(track => new ImportedTrack(track.Index, track.Name, track.InstrumentName, track.NoteCount, HandsOf(import.Notes, track.Index)))
            .ToList();
        return new ImportedPiece(
            fileName,
            SourceFormat.Midi,
            tracks,
            import.Notes,
            import.Meter,
            KeySignature.FromMidi(import),
            import.End,
            import.Report,
            import,
            null,
            null);
    }

    private static ImportedPiece FromMusicXml(string fileName, ReadOnlySpan<byte> data)
    {
        byte[] score = MusicXmlImporter.ReadScoreXml(data);
        MusicXmlImport import = MusicXmlImporter.Import(score);
        var tracks = import.Parts
            .Where(part => part.NoteCount > 0)
            .Select(part => new ImportedTrack(part.Index, part.Name, part.InstrumentName, part.NoteCount, HandsOf(import.Notes, part.Index)))
            .ToList();
        return new ImportedPiece(
            fileName,
            SourceFormat.MusicXml,
            tracks,
            import.Notes,
            import.Meter,
            KeySignature.FromMusicXml(import),
            import.End,
            import.Report,
            null,
            import,
            score);
    }

    private static TrackHands HandsOf(IReadOnlyList<Note> notes, int track)
    {
        var hands = notes.Where(note => note.Track == track && note.Hand is not null).Select(note => note.Hand!).ToList();
        if (hands.Count == 0)
        {
            return TrackHands.None;
        }

        return hands.Any(hand => hand.Attribution.Provenance == Provenance.Inferred) ? TrackHands.Inferred : TrackHands.Imported;
    }

    private static ImportRejection Rejection(ImportRejectionReason reason, string? because = null) => reason switch
    {
        ImportRejectionReason.Empty => new(
            reason,
            static w => w.Say("import.pieceImporter.thisFileIsEmpty"),
            static w => w.Say("import.pieceImporter.exportThePieceAgainAnd")),
        ImportRejectionReason.TooLarge => new(
            reason,
            static w => w.Say("import.pieceImporter.thisFileIsLargerThan"),
            static w => w.Say("import.pieceImporter.exportOnlyTheMovementOr")),
        ImportRejectionReason.Pdf => new(
            reason,
            static w => w.Say("import.pieceImporter.thisLooksLikeAPdf"),
            NotationTip),
        ImportRejectionReason.Image => new(
            reason,
            static w => w.Say("import.pieceImporter.thisLooksLikeAnImage"),
            static w => w.Say("import.pieceImporter.motiffLabCannotReadScanned")),
        ImportRejectionReason.Audio => new(
            reason,
            static w => w.Say("import.pieceImporter.thisLooksLikeAnAudio"),
            static w => w.Say("import.pieceImporter.motiffLabReadsNotationFiles")),
        ImportRejectionReason.NoNotes => new(
            reason,
            static w => w.Say("import.pieceImporter.thisFileHoldsNoNotes"),
            static w => w.Say("import.pieceImporter.checkThatYouExportedThe")),
        _ => new(
            ImportRejectionReason.NotMusic,
            because is null
                ? static w => w.Say("import.pieceImporter.motiffLabCannotTellWhat")
                : w => w.Say("import.pieceImporter.notMusicBecause", ("reason", because)),
            static w => w.Say("import.pieceImporter.itReadsMidMusicxmlAnd", ("notationTip", NotationTip(w)))),
    };
}

/// <summary>Either the imported piece or why the file could not be imported; exactly one is set.</summary>
public sealed record PieceImportResult(ImportedPiece? Piece, ImportRejection? Rejection);

/// <summary>Why a file could not be imported, in plain words, with what to try instead (N2).</summary>
/// <param name="Text">Why, in a language; for a damaged or unsupported file, English gives the reader's own words about where it failed.</param>
/// <param name="TipIn">What to try instead, in a language.</param>
public sealed record ImportRejection(ImportRejectionReason Reason, Func<Words, string> Text, Func<Words, string> TipIn)
{
    /// <summary>Why, in plain English.</summary>
    public string Message => Text(Words.English);

    /// <summary>What to try instead, in plain English.</summary>
    public string Tip => TipIn(Words.English);
}

public enum ImportRejectionReason
{
    /// <summary>The file has no bytes.</summary>
    Empty,

    /// <summary>The file is larger than <see cref="PieceImporter.MaxFileBytes"/> (S1-I1).</summary>
    TooLarge,

    Pdf,

    Image,

    Audio,

    /// <summary>Not MIDI or MusicXML, and not a kind of file Motiff Lab recognises.</summary>
    NotMusic,

    /// <summary>MIDI or MusicXML of a kind Stage 1 does not read.</summary>
    Unsupported,

    /// <summary>MIDI or MusicXML too damaged to import.</summary>
    Damaged,

    /// <summary>The file imported but holds no notes.</summary>
    NoNotes,
}