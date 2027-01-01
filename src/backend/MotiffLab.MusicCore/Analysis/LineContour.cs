using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Motifs;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Analysis;

/// <summary>
/// «Куда идёт мелодия» (v1.18 «Сначала сам», plan item 4): where the selection's top line goes, in words a player can sing
/// it by: up or down, by steps or by leaps, a stretch at a time between the line's high and low points, and where its peak
/// is. The line is the motif's melody as every lens reads it (<see cref="MotifTexture.Melody"/>: the top line where notes
/// sound together); a note repeated straight away is one pitch. No line of one note is named. Pure; the words of a hint,
/// never a list of intervals (that is the melody lens's <c>melody.intervals</c>).
/// </summary>
internal static class LineContour
{
    /// <summary>The fact's id (understand's "tryFirst").</summary>
    public const string FactId = "tryFirst.contour";

    /// <summary>A stretch moving against its direction this many times or more goes «волнами».</summary>
    private const int Waves = 2;

    /// <summary>A step is one or two semitones; more is a leap.</summary>
    private const int Step = 2;

    /// <summary>
    /// The line's words, or null where there is no line to name: fewer than two notes in it. Inferred where the line is the
    /// top line of notes sounding together, detected where the notes come one at a time.
    /// </summary>
    /// <param name="chosen">The selection's notes in time order (<see cref="MotifAnalyzer.Chosen"/>).</param>
    /// <param name="name">How a note is named («ми²», "E5") in the key shown.</param>
    public static MotifFact? Fact(IReadOnlyList<Note> chosen, MeterMap meter, Func<Note, string> name, Words w)
    {
        ArgumentNullException.ThrowIfNull(chosen);
        ArgumentNullException.ThrowIfNull(meter);
        ArgumentNullException.ThrowIfNull(name);
        MotifTexture texture = MotifTexture.Read(chosen);
        Note[] line = [.. Distinct(texture.Melody)];
        if (texture.Melody.Count < 2)
        {
            return null;
        }

        string text = line.Length < 2
            ? w.Say("analysis.lineContour.staysOnOneNote", ("name", name(line[0])))
            : $"{Shape(line, w)} {Peak(line, meter, name, w)}";
        FactCertainty certainty = texture.IsSingleLine ? FactCertainty.Detected : FactCertainty.Inferred;
        return new MotifFact(FactId, FactLens.Melody, certainty, text, MotifAnalyzer.LineBasis(!texture.IsSingleLine, w));
    }

    /// <summary>The line with a note repeated straight away kept once.</summary>
    private static IEnumerable<Note> Distinct(IReadOnlyList<Note> melody) =>
        melody.Where((note, i) => i == 0 || note.Pitch.MidiNumber != melody[i - 1].Pitch.MidiNumber);

    /// <summary>
    /// «Сначала вверх шагами, потом вниз скачками.»: the stretches from the first note to the last through the line's high and
    /// low points where they fall inside it, in their order.
    /// </summary>
    private static string Shape(Note[] line, Words w)
    {
        int high = Array.FindIndex(line, note => note.Pitch.MidiNumber == line.Max(static other => other.Pitch.MidiNumber));
        int low = Array.FindIndex(line, note => note.Pitch.MidiNumber == line.Min(static other => other.Pitch.MidiNumber));
        int[] turns = [0, .. new[] { high, low }.Where(i => i > 0 && i < line.Length - 1).Distinct().Order(), line.Length - 1];
        string[] stretches = [.. turns.Zip(turns.Skip(1), (from, to) => Stretch(line, from, to, w))];
        return stretches switch
        {
            [var only] => w.Say("analysis.lineContour.goes", ("only", only)),
            [var first, var second] => w.Say("analysis.lineContour.firstThen", ("first", first), ("second", second)),
            [var first, var second, .. var last] => w.Say("analysis.lineContour.firstThenThen", ("first", first), ("second", second), ("first2", last[0])),
            _ => "",
        };
    }

    /// <summary>«вверх шагами», «вниз шагами и скачками, волнами»: one stretch's direction and how it moves.</summary>
    private static string Stretch(Note[] line, int from, int to, Words w)
    {
        int[] moves = [.. Enumerable.Range(from, to - from).Select(i => line[i + 1].Pitch.MidiNumber - line[i].Pitch.MidiNumber)];
        bool up = line[to].Pitch.MidiNumber > line[from].Pitch.MidiNumber;
        int steps = moves.Count(static move => Math.Abs(move) <= Step);
        int leaps = moves.Length - steps;
        string how = (steps, leaps) switch
        {
            (_, 0) => w.Say("analysis.lineContour.byStep"),
            (0, _) => w.Say("analysis.lineContour.byLeaps"),
            _ when steps >= 2 * leaps => w.Say("analysis.lineContour.mostlyByStep"),
            _ when leaps >= 2 * steps => w.Say("analysis.lineContour.mostlyByLeaps"),
            _ => w.Say("analysis.lineContour.byStepsAndLeaps"),
        };
        bool waves = moves.Count(move => up ? move < 0 : move > 0) >= Waves;
        string direction = up ? w.Say("analysis.melody.up") : w.Say("analysis.melody.down");
        return w.Say("analysis.lineContour.inWaves", ("direction", direction), ("how", how), ("waves", waves));
    }

    /// <summary>«Вершина — ми², такт 3.»; «Начинается с вершины — ми².»; «Вершина — в конце, ми².»</summary>
    private static string Peak(Note[] line, MeterMap meter, Func<Note, string> name, Words w)
    {
        int top = line.Max(static note => note.Pitch.MidiNumber);
        int index = Array.FindIndex(line, note => note.Pitch.MidiNumber == top);
        Note peak = line[index];
        if (index == 0)
        {
            return w.Say("analysis.lineContour.itStartsOnItsPeak", ("name", name(peak)));
        }

        if (index == line.Length - 1)
        {
            return w.Say("analysis.lineContour.itsPeakIsAtThe", ("name", name(peak)));
        }

        int bar = meter.BarAt(peak.Span.Onset).Number;
        return w.Say("analysis.lineContour.itsPeak", ("name", name(peak)), ("bars", w.Bars(bar, bar)));
    }
}