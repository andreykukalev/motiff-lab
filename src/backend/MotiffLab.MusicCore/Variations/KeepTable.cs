namespace MotiffLab.MusicCore.Variations;

/// <summary>
/// A footnote on one cell of the Keep table: the operation keeps the property only in the narrower
/// sense the footnote states.
/// </summary>
/// <param name="Number">The footnote's number in the spec's table, 1–4.</param>
/// <param name="Key">The key of the footnote as the player reads it on the operation card.</param>
/// <param name="ConflictsWith">
/// A property that cannot be kept together with this cell's property for this operation; the
/// operation is off while both are on (footnote 1). Null when there is none.
/// </param>
internal sealed record KeepFootnote(int Number, string Key, KeepProperty? ConflictsWith = null)
{
    /// <summary>The footnote in the player's language.</summary>
    public string TextIn(Words words) => words.Say(Key);
}

/// <summary>One operation's row of the Keep table (S1-E2).</summary>
/// <param name="OperationId">The catalogue id, for example "V1".</param>
/// <param name="NameKey">The key of the operation's name as the player reads it.</param>
/// <param name="ChangesKey">The key of "changes the size of the melody's intervals", completing "&lt;Name&gt; …, so it is off while Keep x is on".</param>
/// <param name="Compatible">The properties the operation can run with kept: the row's ✓ cells.</param>
/// <param name="Footnotes">The row's footnoted cells, each a compatible property.</param>
internal sealed record KeepRow(
    string OperationId,
    string NameKey,
    string ChangesKey,
    IReadOnlySet<KeepProperty> Compatible,
    IReadOnlyDictionary<KeepProperty, KeepFootnote> Footnotes)
{
    /// <summary>The operation's name in the player's language.</summary>
    public string NameIn(Words words) => words.Say(NameKey);

    /// <summary>What it changes, in the player's language.</summary>
    public string WhatItChangesIn(Words words) => words.Say(ChangesKey);
}

/// <summary>A one-tap starting point (S1-E2): what to keep, and the operations it suggests.</summary>
/// <param name="Id">
/// A stable id. Experiment records and track-page invitations store it next to the operation and
/// its parameters, so it never changes once shipped.
/// </param>
/// <param name="LabelKey">The key of the preset as the player reads it, for example "Keep the pitch order, change the rhythm".</param>
/// <param name="Keep">The Keep choices the preset turns on; every other one is turned off.</param>
/// <param name="Operations">The catalogue ids it suggests, in the spec's order. Each runs with <paramref name="Keep"/>.</param>
internal sealed record KeepPreset(string Id, string LabelKey, IReadOnlySet<KeepProperty> Keep, IReadOnlyList<string> Operations)
{
    /// <summary>The preset in the player's language.</summary>
    public string LabelIn(Words words) => words.Say(LabelKey);
}

/// <summary>
/// The Keep table and its presets from the Stage 1 spec, as data: which Keep choices each catalogue
/// operation can run with, its footnotes, and the five presets. Every operation reads its row here,
/// so the enabled state, the disabled reasons and the cards come from one table (S1-E2, AC-S1-10).
/// The table holds every Stage 1 operation, including those this version does not offer yet.
/// </summary>
/// <remarks>
/// The footnotes are enforced where they apply. ¹ V1 is off while Keep melody and Keep rhythm are
/// both on, and its Keep melody check reads the melody's pitches, not their rhythm. ² With a key,
/// the intervals check also accepts sizes kept in scale steps. ³ After a V3 step, the melody check
/// accepts the melody's pitch classes with their octaves changed. ⁴ <see cref="AllowsInversions"/>
/// is false while Keep bass is on. The musicality check in milestone 3 may adjust the table.
/// </remarks>
internal static class KeepTable
{
    public static KeepFootnote MelodyPitchesOnly { get; } = new(1, "variations.keepTable.melodyPitchesOnly", KeepProperty.Rhythm);

    public static KeepFootnote ScaleStepIntervals { get; } = new(2, "variations.keepTable.scaleStepIntervals");

    public static KeepFootnote MelodyPitchClasses { get; } = new(3, "variations.keepTable.melodyPitchClasses");

    public static KeepFootnote UpperVoicesOnly { get; } = new(4, "variations.keepTable.upperVoicesOnly");

    /// <summary>
    /// The table's rows in the spec's order: rhythm, melody, accompaniment, voicing, difficulty, then V14 Ornament and
    /// V15 Reharmonise from the redesign (decision record 0018, section 7). V13
    /// Articulation, added for the Explore experiments, sits with the rhythm operations. Keep rhythm
    /// covers onsets and lengths, so it rules V13 out even though V13 keeps every onset.
    /// </summary>
    public static IReadOnlyList<KeepRow> Rows { get; } =
    [
        Row("V1", "variations.operation.rhythmReshape.name", "variations.operation.rhythmReshape.changes",
            [KeepProperty.Pitches, KeepProperty.PitchOrder, KeepProperty.Contour, KeepProperty.Intervals, KeepProperty.Melody, KeepProperty.Bass, KeepProperty.Harmony, KeepProperty.Register],
            (KeepProperty.Melody, MelodyPitchesOnly)),
        Row("V13", "variations.operation.articulation.name", "variations.operation.articulation.changes",
            [KeepProperty.Pitches, KeepProperty.PitchOrder, KeepProperty.Contour, KeepProperty.Intervals, KeepProperty.Melody, KeepProperty.Bass, KeepProperty.Harmony, KeepProperty.Register]),
        Row("V7", "variations.operation.densityRests.name", "variations.operation.densityRests.changes",
            [KeepProperty.PitchOrder, KeepProperty.Contour, KeepProperty.Bass, KeepProperty.Harmony, KeepProperty.Register]),
        Row("V8", "variations.operation.accentShift.name", "variations.operation.accentShift.changes",
            [.. Enum.GetValues<KeepProperty>()]),
        Row("V4", "variations.operation.melodicSequence.name", "variations.operation.melodicSequence.changes",
            [KeepProperty.Contour, KeepProperty.Intervals, KeepProperty.Rhythm],
            (KeepProperty.Intervals, ScaleStepIntervals)),
        Row("V9", "variations.operation.intervalReshape.name", "variations.operation.intervalReshape.changes",
            [KeepProperty.Contour, KeepProperty.Rhythm, KeepProperty.Bass]),
        Row("V10", "variations.operation.changeDirection.name", "variations.operation.changeDirection.changes",
            [KeepProperty.Rhythm, KeepProperty.Bass]),
        Row("V11", "variations.operation.passingNeighbourNotes.name", "variations.operation.passingNeighbourNotes.changes",
            [KeepProperty.Bass, KeepProperty.Harmony, KeepProperty.Register]),
        Row("V2", "variations.operation.accompanimentPattern.name", "variations.operation.accompanimentPattern.changes",
            [KeepProperty.Melody, KeepProperty.Harmony]),
        Row("V12", "variations.operation.bassPattern.name", "variations.operation.bassPattern.changes",
            [KeepProperty.Melody, KeepProperty.Harmony]),
        Row("V3", "variations.operation.voicingRegister.name", "variations.operation.voicingRegister.changes",
            [KeepProperty.Rhythm, KeepProperty.Melody, KeepProperty.Bass, KeepProperty.Harmony],
            (KeepProperty.Melody, MelodyPitchClasses), (KeepProperty.Bass, UpperVoicesOnly)),
        Row("V6", "variations.operation.simplify.name", "variations.operation.simplify.changes",
            [KeepProperty.Contour, KeepProperty.Harmony]),
        Row("V14", "variations.operation.ornament.name", "variations.operation.ornament.changes",
            [KeepProperty.Bass, KeepProperty.Harmony]),
        Row("V15", "variations.operation.reharmonise.name", "variations.operation.reharmonise.changes",
            [KeepProperty.Contour, KeepProperty.Intervals, KeepProperty.Rhythm, KeepProperty.Melody]),
    ];

    /// <summary>The five presets, in the spec's order; Keep melody also suggests V15 and Keep bass V14 (0018).</summary>
    public static IReadOnlyList<KeepPreset> Presets { get; } =
    [
        new("keep-pitch-order", "variations.preset.keepPitchOrder", new HashSet<KeepProperty> { KeepProperty.PitchOrder }, ["V1", "V7", "V8"]),
        new("keep-rhythm", "variations.preset.keepRhythm", new HashSet<KeepProperty> { KeepProperty.Rhythm }, ["V9", "V10", "V4"]),
        new("keep-melody", "variations.preset.keepMelody", new HashSet<KeepProperty> { KeepProperty.Melody }, ["V2", "V12", "V3", "V15"]),
        new("keep-bass", "variations.preset.keepBass", new HashSet<KeepProperty> { KeepProperty.Bass }, ["V3", "V14"]),
        new("keep-contour", "variations.preset.keepContour", new HashSet<KeepProperty> { KeepProperty.Contour }, ["V9"]),
    ];

    /// <summary>The row of this catalogue id, or null when the table has none.</summary>
    public static KeepRow? Find(string operationId) => Rows.FirstOrDefault(row => row.OperationId == operationId);

    /// <summary>The preset with this id, or null.</summary>
    public static KeepPreset? FindPreset(string id) => Presets.FirstOrDefault(preset => preset.Id == id);

    /// <summary>
    /// Why the Keep choices rule the operation out, or null when it can run: the kept properties
    /// without a ✓ in its row, or two kept properties a footnote says cannot both be on.
    /// </summary>
    /// <exception cref="ArgumentException">The table has no row for <paramref name="operationId"/>.</exception>
    public static string? DisabledReason(string operationId, IReadOnlySet<KeepProperty> keep) => DisabledReason(operationId, keep, Words.English);

    /// <summary>Why the Keep choices rule the operation out, in the player's language (#134), or null when it can run.</summary>
    public static string? DisabledReason(string operationId, IReadOnlySet<KeepProperty> keep, Words words)
    {
        ArgumentNullException.ThrowIfNull(keep);
        KeepRow row = Find(operationId) ?? throw new ArgumentException($"The Keep table has no row for {operationId}.", nameof(operationId));
        foreach ((KeepProperty property, KeepFootnote footnote) in row.Footnotes.OrderBy(static cell => cell.Key))
        {
            if (footnote.ConflictsWith is { } other && keep.Contains(property) && keep.Contains(other))
            {
                return words.Say("variations.keepTable.cannotBoth", ("operation", row.NameIn(words)), ("changes", row.WhatItChangesIn(words)), ("one", Both(property)), ("other", Both(other)));
            }
        }

        KeepProperty[] blocking = [.. Enum.GetValues<KeepProperty>().Where(property => keep.Contains(property) && !row.Compatible.Contains(property))];
        return blocking.Length == 0
            ? null
            : words.Say(
                "variations.keepTable.off", ("operation", row.NameIn(words)), ("changes", row.WhatItChangesIn(words)),
                ("kept", words.Joined([.. blocking.Select(property => words.Say("variations.keepProperty.choice", ("property", $"{property}")))])),
                ("count", blocking.Length));

        string Both(KeepProperty property) => words.Say("variations.keepProperty.both", ("property", $"{property}"));
    }

    /// <summary>Whether V3 may change a chord's inversion: not while Keep bass is on (footnote 4).</summary>
    public static bool AllowsInversions(IReadOnlySet<KeepProperty> keep)
    {
        ArgumentNullException.ThrowIfNull(keep);
        return !keep.Contains(KeepProperty.Bass);
    }

    /// <summary>
    /// Whether one of the steps, by catalogue id, keeps <paramref name="property"/> only in the sense
    /// of <paramref name="footnote"/>, so the check of the whole chain accepts that sense.
    /// </summary>
    internal static bool Qualifies(IEnumerable<string> operationIds, KeepProperty property, KeepFootnote footnote) =>
        operationIds.Any(id => Find(id) is { } row && row.Footnotes.TryGetValue(property, out KeepFootnote? cell) && cell == footnote);

    private static KeepRow Row(string id, string nameKey, string changesKey, KeepProperty[] compatible, params (KeepProperty Property, KeepFootnote Footnote)[] footnotes) =>
        new(id, nameKey, changesKey, compatible.ToHashSet(), footnotes.ToDictionary(static cell => cell.Property, static cell => cell.Footnote));

    /// <summary>The property as the Keep chips name it: «порядок высот».</summary>
    public static string NameOf(KeepProperty property, Words words) => words.Say("variations.keepProperty.name", ("property", $"{property}"));
}