using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Import.Transcription;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Facade;

/// <summary>How a call asks the open piece's notes to be written.</summary>
/// <param name="Title">The title over them.</param>
/// <param name="Heard">Whether they were heard in a recording.</param>
/// <param name="Readable">For notes heard: written for reading, not as played.</param>
internal sealed record NotationStyle(string Title, bool Heard, bool Readable)
{
    /// <summary>For notes heard, written for reading: with the marks of the playing that matter («Для чтения», <see cref="PlayedMarks.Significant"/>).</summary>
    public bool Marked { get; init; }

    /// <summary>Only the top staff (<see cref="NotationRequest.TopStaff"/>).</summary>
    public bool TopStaff { get; init; }

    /// <summary>The bars written; null for all.</summary>
    public BarRange? Bars { get; init; }

    /// <summary>What stands above the original.</summary>
    public IReadOnlyList<NotationOssia> Ossias { get; init; } = [];

    /// <summary>The lines and pages the piece keeps, for all its bars and staves: the notation breaks where each begins (decision record 0047).</summary>
    public ScoreLines? Lines { get; init; }

    /// <summary>What a <c>notation</c> request asks.</summary>
    public static NotationStyle Of(Request request, Project project, ImportedPiece piece, Func<TickSpan> selection)
    {
        BarRange? bars = NotationRequest.ExcerptOf(request, piece.Meter, piece.End, selection);
        bool topStaff = NotationRequest.TopStaff(request);
        return new NotationStyle(request.Text("title") ?? Path.GetFileNameWithoutExtension(piece.FileName), Transcribed.IsHeard(piece), request.Bool("readable") ?? true)
        {
            Marked = NotationRequest.ForReading(request),
            TopStaff = topStaff,
            Bars = bars,
            Lines = bars is null && !topStaff ? PieceLayout.Of(project, piece).Shown?.Lines : null,
        };
    }
}

/// <summary>The open piece's notes written as notation (0008), in the key shown and as the call asks (<see cref="NotationStyle"/>).</summary>
internal static class PieceNotation
{
    /// <summary>The piece's own notes: as its source writes them while nothing of the piece or the call <paramref name="changed"/> them.</summary>
    public static GeneratedNotation Whole(ImportedPiece piece, KeyView view, NotationStyle style, bool changed)
    {
        if (style.Heard || changed || style.Bars is not null || style.Ossias.Count > 0 || view.Spelling is not null || style.TopStaff)
        {
            return Of(piece, view, view.Notes, piece.End, style, recording: true);
        }

        IReadOnlyList<PlaybackTempo> tempos = PlaybackScore.FromPiece(piece).Tempos;
        return piece.MusicXml is { } xml
            ? NotationGenerator.FromMusicXml(xml, style.Title, tempos, style.Lines)
            : NotationGenerator.FromMidi(piece.Midi!, style.Title, tempos: tempos, lines: style.Lines);
    }

    /// <summary>A variation of the piece's notes, to the end of the last of them when it is longer than the piece.</summary>
    public static GeneratedNotation Of(ImportedPiece piece, KeyView view, Note[] variation, NotationStyle style)
    {
        Tick end = variation.Length == 0 ? piece.End : variation.Max(static note => note.Span.End);
        return Of(piece, view, variation, end > piece.End ? end : piece.End, style, recording: false);
    }

    /// <param name="recording">For notes heard, written for reading: the piece's own, which take the reading rules (0037, section 6); a variation of them does not.</param>
    private static GeneratedNotation Of(ImportedPiece piece, KeyView view, IEnumerable<Note> notes, Tick end, NotationStyle style, bool recording)
    {
        // The tempo is marked as music-core plays it (version 0.5.4): notated or the player's "♩ = 92", inferred "♩ ≈ 92".
        PlaybackScore played = PlaybackScore.FromPiece(piece);
        if (!style.Heard)
        {
            // Notes with a source record are written as the score prints them («Как напечатано», step 1).
            PrintedNotation? printed = piece.MusicXml is { } source ? PrintedNotation.Of(source) : null;
            return NotationGenerator.Generate(notes, piece.Meter, view.Written, end, style.Title, bars: style.Bars, ossias: style.Ossias, spelling: view.Spelling, tempos: played.Tempos, printed: printed, topStaff: style.TopStaff, repeats: style.TopStaff ? null : RepeatSigns.Of(piece), lines: style.Lines);
        }

        // For reading the pedal holds the notes of the recording it sustains (v1.8 з-3а); as played it is written as "Ped." and "*".
        TickSpan[] pedal = [.. played.Pedal.Select(static held => held.Span)];
        if (!style.Readable)
        {
            return NotationGenerator.Generate(notes, piece.Meter, view.Written, end, style.Title, playedTempos: played.Tempos, pedal: pedal, bars: style.Bars, ossias: style.Ossias, spelling: view.Spelling, tempos: played.Tempos, topStaff: style.TopStaff, lines: style.Lines);
        }

        // The piece's own notes heard on a frame from the Notes take their bars' rhythm (0037, section 7; v1.8 з-5).
        IReadOnlyList<BeatPlaces?>? places = recording ? piece.Bars?.Reference?.Places : null;
        return NotationGenerator.Generate(
            notes, piece.Meter, view.Written, end, style.Title, asHeard: true, playedTempos: style.Marked ? played.Tempos : null, pedal: pedal, bars: style.Bars, ossias: style.Ossias,
            marks: style.Marked ? PlayedMarks.Significant : PlayedMarks.All, spelling: view.Spelling, tempos: played.Tempos, recording: recording, places: places, topStaff: style.TopStaff, lines: style.Lines);
    }
}