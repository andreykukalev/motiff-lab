using MotiffLab.MusicCore.Pieces;

namespace MotiffLab.MusicCore.Projects;

/// <summary>
/// A stretch of a recording the musician saved to come back to, or, without an end, a mark at a point of it (brief
/// 4.13.10; project file version 24, decision record 0042). Times are whole milliseconds of the recording, as its length
/// is (<see cref="PieceOriginal.DurationMs"/>); the name is the musician's, cleaned as a page bookmark's is.
/// </summary>
/// <param name="EndMs">Where the segment ends, after its start; null for a mark at a point.</param>
public sealed record RecordingSegment(string Id, string? Name, long StartMs, long? EndMs, DateTimeOffset CreatedAt)
{
    public string Id { get; } = !string.IsNullOrWhiteSpace(Id) ? Id : throw new ArgumentException("A segment needs an id.", nameof(Id));

    public string? Name { get; } = PageBookmark.Clean(Name);

    public long StartMs { get; } = StartMs >= 0 ? StartMs : throw new ArgumentOutOfRangeException(nameof(StartMs), StartMs, "A segment starts at 0 ms or later.");

    public long? EndMs { get; } = EndMs is null || EndMs > StartMs ? EndMs : throw new ArgumentOutOfRangeException(nameof(EndMs), EndMs, "A segment ends after its start.");

    /// <summary>
    /// Whether the segment lies within a recording of <paramref name="durationMs"/>; always while the length is not known.
    /// Checked when the musician makes or moves one, never on reading: two devices' copies merged may hold one past the
    /// length only one of them knew (decision record 0042), and the app plays it up to the sound it has.
    /// </summary>
    public bool IsWithin(long? durationMs) => durationMs is not { } length || (EndMs ?? StartMs) <= length;
}

/// <summary>
/// How a recording sounds when the musician picks music up from it by ear (brief 4.13.10, canvas B-147 «Звук записи»;
/// project file version 24): the speed without a change of pitch, the pause between laps of a segment, and the pitch moved
/// by semitones and cents. The limits are here and nowhere else.
/// </summary>
public sealed record RecordingSound(int SpeedPercent, int PauseMs, int Semitones, int Cents)
{
    /// <summary>The speed limits, the notes' own (<see cref="ResumePoint.TempoPercent"/>, brief 4.4.5).</summary>
    public const int MinSpeedPercent = ResumePoint.MinTempoPercent;

    public const int MaxSpeedPercent = ResumePoint.MaxTempoPercent;

    /// <summary>The recording's own speed.</summary>
    public const int RecordedSpeedPercent = 100;

    /// <summary>The longest pause between laps: 3 seconds.</summary>
    public const int MaxPauseMs = 3000;

    /// <summary>The pitch moves an octave either way at most.</summary>
    public const int MaxSemitones = 12;

    /// <summary>The fine tuning, half a semitone either way at most, in steps of 1 (Andrei, 2026-12-16).</summary>
    public const int MaxCents = 50;

    /// <summary>The recording as it is: its own speed, no pause, its own pitch («Вернуть как в записи»).</summary>
    public static RecordingSound AsRecorded { get; } = new(RecordedSpeedPercent, 0, 0, 0);

    public int SpeedPercent { get; } = SpeedPercent is >= MinSpeedPercent and <= MaxSpeedPercent
        ? SpeedPercent
        : throw new ArgumentOutOfRangeException(nameof(SpeedPercent), SpeedPercent, $"The speed is {MinSpeedPercent} to {MaxSpeedPercent} percent.");

    public int PauseMs { get; } = PauseMs is >= 0 and <= MaxPauseMs
        ? PauseMs
        : throw new ArgumentOutOfRangeException(nameof(PauseMs), PauseMs, $"The pause between laps is 0 to {MaxPauseMs} ms.");

    public int Semitones { get; } = Math.Abs(Semitones) <= MaxSemitones
        ? Semitones
        : throw new ArgumentOutOfRangeException(nameof(Semitones), Semitones, $"The pitch moves by -{MaxSemitones} to {MaxSemitones} semitones.");

    public int Cents { get; } = Math.Abs(Cents) <= MaxCents
        ? Cents
        : throw new ArgumentOutOfRangeException(nameof(Cents), Cents, $"The fine tuning is -{MaxCents} to {MaxCents} cents.");

    /// <summary>The same speed and pause at the recording's own pitch («Сбросить»; Andrei, 2026-12-16).</summary>
    public RecordingSound WithPitchReset() => new(SpeedPercent, PauseMs, 0, 0);

    /// <summary>The sound with each value brought into its limits: a later build's wider value reads as the limit here.</summary>
    public static RecordingSound Clamped(int speedPercent, int pauseMs, int semitones, int cents) => new(
        Math.Clamp(speedPercent, MinSpeedPercent, MaxSpeedPercent),
        Math.Clamp(pauseMs, 0, MaxPauseMs),
        Math.Clamp(semitones, -MaxSemitones, MaxSemitones),
        Math.Clamp(cents, -MaxCents, MaxCents));
}

/// <summary>
/// What the musician made on one recording of a piece (brief 4.13.10; project file version 24, decision record 0042): its
/// saved segments and marks, one list in time order, and how it sounds. Kept with the recording's original as the marks on
/// a PDF's pages are (<see cref="DocumentMarks"/>): by the original's id (<see cref="SourcesLayer.Recordings"/>), and on
/// its tombstone once it is removed, so the same file added again brings it back.
/// </summary>
public sealed record RecordingWork
{
    /// <summary>Nothing made yet: no segments, the sound as recorded.</summary>
    public static RecordingWork Empty { get; } = new();

    /// <summary>The segments and marks, by where they start (a mark before a segment from the same point), each id once.</summary>
    /// <exception cref="ArgumentException">Two share an id.</exception>
    public IReadOnlyList<RecordingSegment> Segments
    {
        get;
        init => field = value.Select(static segment => segment.Id).Distinct(StringComparer.Ordinal).Count() == value.Count
            ? [.. value.OrderBy(static segment => segment.StartMs).ThenBy(static segment => segment.EndMs ?? segment.StartMs).ThenBy(static segment => segment.Id, StringComparer.Ordinal)]
            : throw new ArgumentException("Two segments share an id.", nameof(Segments));
    } = [];

    public RecordingSound Sound { get; init; } = RecordingSound.AsRecorded;

    public bool IsEmpty => Segments.Count == 0 && Sound == RecordingSound.AsRecorded;

    /// <summary>
    /// The work with a segment from <paramref name="startMs"/> to <paramref name="endMs"/>, or with no end a mark at that
    /// point, named or not, its id from <paramref name="ids"/>.
    /// </summary>
    /// <exception cref="ArgumentOutOfRangeException">It starts before 0, ends at or before its start, or lies past <paramref name="durationMs"/>.</exception>
    public RecordingWork Add(long startMs, long? endMs, string? name, DateTimeOffset now, IdSource ids, long? durationMs)
    {
        ArgumentNullException.ThrowIfNull(ids);
        return Put(new RecordingSegment(ids.Next("sg_", Segments.Select(static segment => segment.Id)), name, startMs, endMs, now), durationMs);
    }

    /// <summary>The work with a segment the musician removed put back as it was, under its own id (the undo of <see cref="Remove"/>).</summary>
    /// <exception cref="ArgumentException">The id is taken.</exception>
    /// <exception cref="ArgumentOutOfRangeException">It lies past <paramref name="durationMs"/>.</exception>
    public RecordingWork Restore(RecordingSegment segment, long? durationMs)
    {
        ArgumentNullException.ThrowIfNull(segment);
        return Find(segment.Id) is null ? Put(segment, durationMs) : throw new ArgumentException($"There is a segment {segment.Id} already.", nameof(segment));
    }

    /// <summary>The work with the segment <paramref name="id"/> as <paramref name="change"/> makes it of the one kept; its id and time of making stay.</summary>
    /// <exception cref="KeyNotFoundException">No segment has the id.</exception>
    /// <exception cref="ArgumentOutOfRangeException">As <see cref="Add"/>.</exception>
    public RecordingWork Change(string id, Func<RecordingSegment, (string? Name, long StartMs, long? EndMs)> change, long? durationMs)
    {
        ArgumentNullException.ThrowIfNull(change);
        RecordingSegment kept = Find(id) ?? throw new KeyNotFoundException($"There is no segment {id}.");
        (string? name, long startMs, long? endMs) = change(kept);
        return (this with { Segments = [.. Segments.Where(segment => segment.Id != id)] }).Put(new RecordingSegment(id, name, startMs, endMs, kept.CreatedAt), durationMs);
    }

    /// <exception cref="KeyNotFoundException">No segment has the id.</exception>
    public RecordingWork Remove(string id) =>
        Find(id) is not null ? this with { Segments = [.. Segments.Where(segment => segment.Id != id)] } : throw new KeyNotFoundException($"There is no segment {id}.");

    public RecordingSegment? Find(string id) => Segments.FirstOrDefault(segment => segment.Id == id);

    private RecordingWork Put(RecordingSegment segment, long? durationMs) => segment.IsWithin(durationMs)
        ? this with { Segments = [.. Segments, segment] }
        : throw new ArgumentOutOfRangeException(nameof(segment), segment.EndMs ?? segment.StartMs, $"The recording is {durationMs} ms long.");

    public bool Equals(RecordingWork? other) => other is not null && Segments.SequenceEqual(other.Segments) && Sound == other.Sound;

    public override int GetHashCode() => HashCode.Combine(Segments.Count, Sound);
}

/// <summary>A piece's recordings with what the musician made on them (<see cref="RecordingWork"/>), read and kept by the recording's id.</summary>
internal static class RecordingWorks
{
    /// <summary>What the musician made on the recording <paramref name="id"/>; nothing for an original without any.</summary>
    public static RecordingWork RecordingOf(this Project project, string id)
    {
        ArgumentNullException.ThrowIfNull(project);
        return project.Sources.Recordings.GetValueOrDefault(id) ?? RecordingWork.Empty;
    }

    /// <summary>
    /// What the musician made on the piece's recordings, each under the id <paramref name="originals"/> know the same file
    /// by (its fingerprint, else its id): a recording added on two devices has an id of its own on each, and one copy's
    /// originals are laid over the other's when they meet (<see cref="PieceOriginals.Merge"/>).
    /// </summary>
    public static Dictionary<string, RecordingWork> RecordingsOnto(this Project project, IReadOnlyList<PieceOriginal> originals)
    {
        Dictionary<string, RecordingWork> onto = new(StringComparer.Ordinal);
        foreach ((string id, RecordingWork work) in project.Sources.Recordings)
        {
            string? sha = project.FindOriginal(id)?.Sha256;
            onto[(sha is null ? null : originals.FirstOrDefault(original => original.Matches(sha)))?.Id ?? id] = work;
        }

        return onto;
    }

    /// <summary>
    /// The piece with <paramref name="work"/> in place of what the recording <paramref name="id"/> had; what a later
    /// build's file held of it (<see cref="ProjectFile.RecordingsPath"/>) goes with it.
    /// </summary>
    /// <exception cref="KeyNotFoundException">No live recording has the id.</exception>
    public static Project WithRecording(this Project project, string id, RecordingWork work)
    {
        ArgumentNullException.ThrowIfNull(project);
        ArgumentNullException.ThrowIfNull(work);
        if (project.FindOriginal(id) is not { Kind: OriginalKind.Audio })
        {
            throw new KeyNotFoundException($"There is no recording {id} in this piece.");
        }

        Dictionary<string, RecordingWork> all = OriginalOperations.Without(project.Sources.Recordings, id);
        if (!work.IsEmpty)
        {
            all[id] = work;
        }

        return project with { Sources = project.Sources with { Recordings = all }, UnknownFields = OriginalOperations.Without(project.UnknownFields, ProjectFile.RecordingsPath + id) };
    }

    /// <summary>
    /// The piece with the segments and sound <paramref name="tombstone"/> kept for the recording <paramref name="live"/>,
    /// which is back among its originals; as it is when the original is no recording.
    /// </summary>
    public static Project WithRecordingBack(this Project project, PieceOriginal live, RemovedOriginal tombstone) =>
        live.Kind == OriginalKind.Audio ? project.WithRecording(live.Id, tombstone.Recording) : project;
}