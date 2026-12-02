using System.Globalization;
using System.Xml.Linq;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Notation;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Playback;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Import.Transcription;

/// <summary>What a score written as MEI holds, counted as the v1.8 plan's readability measure counts it.</summary>
/// <param name="Chords">Written chords: chords and notes outside a chord, grace notes left out, a tie's continuation counted.</param>
/// <param name="Tied">Notes tied on: a chord's tie counts each note.</param>
/// <param name="ThirtySeconds">Notes, chords and rests of a 32nd or shorter.</param>
internal sealed record NotationCounts(int Bars, int Chords, int Rests, int Tied, int Tuplets, int ThirtySeconds)
{
    private static readonly XNamespace s_mei = "http://www.music-encoding.org/ns/mei";

    public static NotationCounts Of(string mei)
    {
        XElement root = XElement.Parse(mei);
        XElement[] layered = [.. root.Descendants(s_mei + "layer").SelectMany(layer => layer.Descendants())];
        int chords = layered.Count(element => element.Name == s_mei + "chord" && element.Attribute("grace") is null)
            + layered.Count(element => element.Name == s_mei + "note" && element.Parent?.Name != s_mei + "chord" && element.Attribute("grace") is null);
        int tied = root.Descendants(s_mei + "note").Count(note => (string?)note.Attribute("tie") is "i" or "m") + root.Descendants(s_mei + "tie").Count();
        int short32 = layered.Count(element => element.Name.LocalName is "note" or "chord" or "rest" && (string?)element.Attribute("dur") is "32" or "64" or "128"
            && element.Parent?.Name != s_mei + "chord" && element.Attribute("grace") is null);
        return new NotationCounts(root.Descendants(s_mei + "measure").Count(), chords, root.Descendants(s_mei + "rest").Count(), tied,
            root.Descendants(s_mei + "tuplet").Count(), short32);
    }

    /// <summary>The plan's limit on readability: no more of each symbol per bar than the print has, times 1.3.</summary>
    public const double PrintAllowance = 1.3;

    /// <summary>The counts per bar: chords, rests, tied notes, tuplets and 32nds.</summary>
    public double[] Bar() => [.. new[] { Chords, Rests, Tied, Tuplets, ThirtySeconds }.Select(count => (double)count / Math.Max(1, Bars))];

    /// <summary>The counts per bar: chords, rests, tied notes, tuplets and 32nds, written "c / r / t / u / s".</summary>
    public string PerBar() => string.Join(" / ", Bar().Select(value => value.ToString("0.00", CultureInfo.InvariantCulture)));

    /// <summary>
    /// How far the notes go past the plan's readability target against <paramref name="print"/>: per bar, the chords,
    /// rests, tied notes, tuplets and 32nds beyond the print's times <see cref="PrintAllowance"/>, summed; 0 meets it.
    /// </summary>
    public double OverPrint(NotationCounts print)
    {
        ArgumentNullException.ThrowIfNull(print);
        return Bar().Zip(print.Bar(), (written, printed) => Math.Max(0, written - (PrintAllowance * printed))).Sum();
    }
}

/// <summary>
/// The v1.8 plan's measures («Как замерить улучшение», з-1) of one way of writing a recording's notes against what was
/// played: the print's downbeats on the written bar lines, bars and pickup, a doubled or halved tempo, notes at their
/// bar and beat, readability against the print, and the guards (no pitch changed, no note added, every deliberate
/// deviation kept as played).
/// </summary>
internal sealed record RecordingMeasures
{
    public required string Case { get; init; }

    public required string Variant { get; init; }

    /// <summary>Downbeats of the print within an eighth of their beat of a written bar line, of all.</summary>
    public required (int On, int Of) Downbeats { get; init; }

    public required int WrittenBars { get; init; }

    public required int TruthBars { get; init; }

    /// <summary>The pickup written and played, in quarters.</summary>
    public required (double Written, double Played) Pickup { get; init; }

    /// <summary>Quarters written for a quarter played, the median over the bars: 2 or 0.5 is a doubled or halved tempo.</summary>
    public required double TempoRatio { get; init; }

    /// <summary>Notes heard inside the print written in their bar and within an eighth of a beat of their place; at their place in any bar; of all.</summary>
    public required (int InBar, int OnBeat, int Of) Notes { get; init; }

    public required NotationCounts Written { get; init; }

    public required NotationCounts Print { get; init; }

    public required int ChangedPitches { get; init; }

    public required int AddedNotes { get; init; }

    public required int LostNotes { get; init; }

    /// <summary>Deliberate deviations heard by the engine and written as played, of those heard.</summary>
    public required (int Kept, int Heard) Deviations { get; init; }

    public bool TempoDoubled => Math.Abs(Math.Log2(TempoRatio)) >= 0.5;

    /// <summary>The measures as one line of the ratchet: name=value pairs, numbers only; "print" is the print's counts per bar, for reading.</summary>
    public string Line() => string.Create(CultureInfo.InvariantCulture,
        $"{Case} {Variant}: downbeats={Downbeats.On}/{Downbeats.Of} bars={WrittenBars}/{TruthBars} pickup={Pickup.Written:0.##}/{Pickup.Played:0.##} tempo={TempoRatio:0.00} "
        + $"inBar={Notes.InBar}/{Notes.Of} onBeat={Notes.OnBeat}/{Notes.Of} chords={Written.Chords} rests={Written.Rests} tied={Written.Tied} tuplets={Written.Tuplets} "
        + $"32nds={Written.ThirtySeconds} overPrint={Written.OverPrint(Print):0.00} print={Print.PerBar().Replace(" ", "", StringComparison.Ordinal)} changed={ChangedPitches} added={AddedNotes} lost={LostNotes} kept={Deviations.Kept}/{Deviations.Heard}");
}

/// <summary>Measures how the notes heard in a recording are written (<see cref="RecordingMeasures"/>), on the recording's own clock.</summary>
internal static class RecordingMeasure
{
    /// <summary>A quarter in canonical ticks, for lengths in quarters.</summary>
    private const double Quarter = CanonicalTime.TicksPerQuarter;

    /// <summary>How near in seconds a note heard must be to a deviation played to be its note.</summary>
    private const double Heard = 0.07;

    /// <param name="heard">The piece imported from the engine's MIDI.</param>
    /// <param name="written">The piece as written: on its bars, or <paramref name="heard"/> itself.</param>
    /// <param name="print">The piece's Notes, as printed.</param>
    public static RecordingMeasures Of(string variant, RecordingTruth truth, ImportedPiece heard, ImportedPiece written, ImportedPiece print)
    {
        MidiImport engine = heard.Midi!;
        HeardClock played = HeardClock.OfEngine(engine), clock = HeardClock.Of(written, engine);
        Dictionary<string, Note> notes = written.Notes.ToDictionary(note => note.Id);
        return new RecordingMeasures
        {
            Case = truth.Case,
            Variant = variant,
            Downbeats = (truth.Downbeats.Count(beat => OnBarLine(beat, written, clock)), truth.Downbeats.Count()),
            WrittenBars = written.Meter.BarsBefore(Last(written)).Count(),
            TruthBars = truth.Bars,
            Pickup = (PickupWritten(written) / Quarter, truth.Pickup / Quarter),
            TempoRatio = TempoRatio(truth, clock),
            Notes = Placed(truth, heard, played, written, notes),
            Written = NotationCounts.Of(Writing(written)),
            Print = NotationCounts.Of(Printing(print)),
            ChangedPitches = heard.Notes.Count(note => notes.TryGetValue(note.Id, out Note? kept) && kept.Pitch != note.Pitch),
            AddedNotes = written.Notes.Count(note => heard.Notes.All(other => other.Id != note.Id)),
            LostNotes = heard.Notes.Count(note => !notes.ContainsKey(note.Id)),
            Deviations = Kept(truth, heard, played, notes, HeardPlaces.Of([.. written.Meter.BarsBefore(written.End)], written.Bars?.Reference?.Places)),
        };
    }

    /// <summary>The notes heard written as the app writes them «Для чтения»: as heard, readable, in the key heard, held under the pedal.</summary>
    public static string Writing(ImportedPiece written)
    {
        KeyChange[] keys = MusicalKey.OfHeard(written.Notes) is { } key ? [new KeyChange(Tick.Zero, key.Fifths)] : [];
        PlaybackScore played = PlaybackScore.FromPiece(written);
        return NotationGenerator.Generate(written.Notes, written.Meter, keys, written.End, "heard", asHeard: true, tempos: played.Tempos, pedal: played.Pedal.Select(held => held.Span), recording: true,
            places: written.Bars?.Reference?.Places).Mei;
    }

    /// <summary>
    /// The pickup written, in ticks: the first bar when it is short; in a frame from the Notes that starts with a stretch
    /// played freely, the Notes' bar «0», which the frame writes as a short bar where that stretch ends (decision record
    /// 0037, section 3).
    /// </summary>
    private static long PickupWritten(ImportedPiece written)
    {
        if (written.Meter.HasPickup)
        {
            return written.Meter.BarAt(Tick.Zero).Span.Duration;
        }

        int index = written.Bars?.Reference?.Numbers.ToList().IndexOf(new GridBarNumber(0)) ?? -1;
        return index > 0 ? written.Meter.GetBar(written.Meter.FirstBarNumber + index).Span.Duration : 0;
    }

    /// <summary>The piece's Notes written as the app writes them («Как напечатано»).</summary>
    public static string Printing(ImportedPiece print)
    {
        KeyChange[] keys = [.. print.Keys.Select(key => new KeyChange(key.At, Math.Clamp(key.Fifths, -7, 7)))];
        PrintedNotation? printed = print.MusicXml is { } source ? PrintedNotation.Of(source) : null;
        return NotationGenerator.Generate(print.Notes, print.Meter, keys, print.End, "print", tempos: PlaybackScore.FromPiece(print).Tempos, printed: printed).Mei;
    }

    /// <summary>Just after the last onset, a 32nd on: a note placed just before a bar line starts that bar.</summary>
    private static Tick Last(ImportedPiece piece) => piece.Notes.Count == 0 ? piece.End : new Tick(piece.Notes.Max(note => note.Span.Onset.Value) + (CanonicalTime.TicksPerQuarter / 8));

    private static double Seconds(HeardClock clock, Tick tick) => clock.MicrosecondsAt(tick) / 1e6;

    private static bool OnBarLine(TruthBeat downbeat, ImportedPiece written, HeardClock clock)
    {
        double tolerance = downbeat.Length / 8;
        Bar bar = written.Meter.BarAt(clock.TickAt((long)Math.Round(downbeat.Seconds * 1e6)));
        return Math.Abs(Seconds(clock, bar.Span.Onset) - downbeat.Seconds) <= tolerance || Math.Abs(Seconds(clock, bar.Span.End) - downbeat.Seconds) <= tolerance;
    }

    private static double TempoRatio(RecordingTruth truth, HeardClock clock)
    {
        TruthBeat[] downbeats = [.. truth.Downbeats];
        var ratios = new List<double>();
        for (int i = 0; i + 1 < downbeats.Length; i++)
        {
            if (downbeats[i + 1].Ordinal != downbeats[i].Ordinal + 1)
            {
                continue;
            }

            double written = Ticks(clock, downbeats[i + 1].Seconds) - Ticks(clock, downbeats[i].Seconds);
            ratios.Add(written / truth.BarTicks(downbeats[i].Ordinal));
        }

        ratios.Sort();
        return ratios.Count == 0 ? 1 : ratios[ratios.Count / 2];
    }

    /// <summary>The written tick at a time, between whole ticks.</summary>
    private static double Ticks(HeardClock clock, double seconds)
    {
        long microseconds = (long)Math.Round(seconds * 1e6);
        Tick tick = clock.TickAt(microseconds);
        long from = clock.MicrosecondsAt(tick), to = clock.MicrosecondsAt(new Tick(tick.Value + 1));
        return tick.Value + (to > from ? (double)(microseconds - from) / (to - from) : 0);
    }

    /// <summary>
    /// Where a time falls in the print as played: its bar ordinal, its bar in the print with the time it is played (1 the
    /// first, 2 again at a repeat) and its offset in canonical ticks, the last eighth of a beat before a bar taken as the bar's start.
    /// </summary>
    private static (int Ordinal, (int Bar, int Pass) Printed, double Offset, double Tolerance)? Truth(RecordingTruth truth, double seconds)
    {
        if (truth.Outside(seconds))
        {
            return null;
        }

        int index = Math.Max(0, truth.Beats.Count(beat => beat.Seconds <= seconds) - 1);
        TruthBeat beat = truth.Beats[index];
        double fraction = Math.Max(0, (seconds - beat.Seconds) / beat.Length);
        double offset = (beat.Index + fraction) * beat.Unit, tolerance = beat.Unit / 8.0;
        TruthBeat next = truth.Beats[Math.Min(index + 1, truth.Beats.Count - 1)];
        (int Bar, int Pass) Played(TruthBeat of) => (of.Bar, truth.Beats.Where(other => other.Bar == of.Bar && other.Ordinal <= of.Ordinal).Select(other => other.Ordinal).Distinct().Count());
        return truth.BarTicks(beat.Ordinal) - offset <= tolerance ? (beat.Ordinal + 1, Played(next), 0, tolerance) : (beat.Ordinal, Played(beat), offset, tolerance);
    }

    private static (int InBar, int OnBeat, int Of) Placed(RecordingTruth truth, ImportedPiece heard, HeardClock played, ImportedPiece written, Dictionary<string, Note> notes)
    {
        int inBar = 0, onBeat = 0, of = 0;
        foreach (Note note in heard.Notes)
        {
            if (Truth(truth, Seconds(played, note.Span.Onset)) is not { } place || !notes.TryGetValue(note.Id, out Note? kept))
            {
                continue;
            }

            of++;
            // A note written just before a bar line, as the grid places it before the notes are written, starts that bar.
            Bar bar = written.Meter.BarAt(new Tick(kept.Span.Onset.Value + (long)place.Tolerance));
            double offset = Math.Max(0, kept.Span.Onset.Value - bar.Span.Onset.Value);
            bool beat = Math.Abs(offset - place.Offset) <= place.Tolerance;
            onBeat += beat ? 1 : 0;
            inBar += beat && (written.Bars?.Reference is null ? bar.Number == place.Ordinal : Numbered(written, bar) == place.Printed) ? 1 : 0;
        }

        return (inBar, onBeat, of);
    }

    /// <summary>
    /// A written bar of a frame from the Notes (decision record 0037) as the truth's print bar: its number in the Notes and
    /// the time it is written (1 the first, 2 again at a repeat), so a note in the wrong pass of a repeat is not in its bar,
    /// as with the bars counted in order; (-1, 0) for a bar inserted or outside the Notes.
    /// </summary>
    private static (int Bar, int Pass) Numbered(ImportedPiece written, Bar bar)
    {
        IReadOnlyList<GridBarNumber> numbers = written.Bars!.Reference!.Numbers;
        int index = bar.Number - written.Meter.FirstBarNumber;
        if (index >= numbers.Count || numbers[index] is not { Printed: int printed, Inserted: 0 })
        {
            return (-1, 0);
        }

        return (printed, numbers.Take(index + 1).Count(number => number == new GridBarNumber(printed)));
    }

    /// <summary>The note heard nearest <paramref name="seconds"/> with <paramref name="pitch"/> (any pitch from middle C up when null), within <see cref="Heard"/>.</summary>
    private static Note? Near(ImportedPiece heard, HeardClock played, double seconds, int? pitch) => heard.Notes
        .Where(note => pitch is { } wanted ? note.Pitch.MidiNumber == wanted : note.Pitch.MidiNumber >= 60)
        .Select(note => (Note: note, Distance: Math.Abs(Seconds(played, note.Span.Onset) - seconds)))
        .Where(near => near.Distance <= Heard)
        .OrderBy(near => near.Distance)
        .Select(near => near.Note)
        .FirstOrDefault();

    /// <summary>The deviations heard and kept as played: an even pair judged where it is written, by the Notes' rhythm when it has <paramref name="places"/>.</summary>
    private static (int Kept, int Heard) Kept(RecordingTruth truth, ImportedPiece heard, HeardClock played, Dictionary<string, Note> notes, HeardPlaces? places)
    {
        long Written(Note note) => places?.Place(note.Span.Onset.Value) ?? note.Span.Onset.Value;
        int kept = 0, found = 0;
        foreach (TruthDeviation deviation in truth.Deviations)
        {
            if (deviation.Kind is "changedChord" or "inserted" or "ornament" && Near(heard, played, deviation.At, deviation.Pitch) is { } note)
            {
                found++;
                kept += notes.TryGetValue(note.Id, out Note? written) && written.Pitch == note.Pitch ? 1 : 0;
            }
            else if (deviation.Kind == "evenDotted" && Near(heard, played, deviation.At, deviation.Pitch) is { } second
                && Near(heard, played, deviation.FirstAt, null) is { } first && notes.TryGetValue(first.Id, out Note? from) && notes.TryGetValue(second.Id, out Note? to))
            {
                found++;
                double quarters = (Written(to) - Written(from)) / Quarter;
                kept += Math.Abs(quarters - deviation.EvenQuarters) < Math.Abs(quarters - deviation.DottedQuarters) ? 1 : 0;
            }
        }

        return (kept, found);
    }
}