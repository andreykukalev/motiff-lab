using MotiffLab.MusicCore.Import.Transcription;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// What versions 0.4 and 0.5 add within version 15, and version 27, and a build before them drops on writing, kept from this
/// device when the online copy has none (<see cref="ProjectSync"/>): the piece's place in its collection
/// (<see cref="Project.PartOf"/>) and, while the notes are the same import, the scan server's page reports
/// (<see cref="ScanOrigin.Pages"/>), the lines the notes stand on (<see cref="Project.Layout"/>), a recording's
/// changes of signature (<see cref="Pieces.BarGrid.Meters"/>) and where in its file the stretch heard started
/// (<see cref="TranscriptionOrigin.SentFromMilliseconds"/>). A margin on a stroke goes with the file, as every stroke does;
/// whether the corrections are off (<see cref="Project.EditsOff"/>) is bookkeeping, and the copy saved last says it.
/// </summary>
internal static class LaterAdditions
{
    /// <summary>The online copy <paramref name="kept"/> with what only this device's, <paramref name="here"/>, has of them.</summary>
    public static Project Kept(Project kept, Project here)
    {
        Project whole = kept.PartOf is null && here.PartOf is { } partOf ? kept with { PartOf = partOf } : kept;
        if (!whole.Source.AsSpan().SequenceEqual(here.Source))
        {
            return whole;
        }

        TranscriptionOrigin? heard = Heard(whole.Transcription, here.Transcription);
        // Lines stand in the bars they were written in: a recording written in other bars online has none of this device's.
        PieceLayout? layout = whole.Layout ?? (Equals(heard?.Bars, here.Transcription?.Bars) ? here.Layout : null);
        return whole with { Scan = Reported(whole, here), Layout = layout, Transcription = heard };
    }

    private static ScanOrigin? Reported(Project kept, Project here) =>
        kept.Scan is { Pages.Count: 0 } scan && here.Scan is { Pages.Count: > 0 } mine ? scan with { Pages = mine.Pages } : kept.Scan;

    private static TranscriptionOrigin? Heard(TranscriptionOrigin? kept, TranscriptionOrigin? here)
    {
        // The changes of signature of a recording's bars, when the online copy has the same grid without them.
        TranscriptionOrigin? heard = kept is { Bars: { Meters.Count: 0 } theirs } && here?.Bars is { Meters.Count: > 0 } bars && theirs.Equals(bars with { Meters = [] })
            ? kept with { Bars = theirs with { Meters = bars.Meters } }
            : kept;
        return heard is { SentFromMilliseconds: null } && here?.SentFromMilliseconds is { } sentFrom ? heard with { SentFromMilliseconds = sentFrom } : heard;
    }
}