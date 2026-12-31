using System.Text.Json;

using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

using static MotiffLab.MusicCore.Tests.Facade.FacadeCalls;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// What is written and a try heard in turn (build 1.37, #1145; instruction of 29 December, part 3, «Сравнить») on bars 1–8 of
/// Für Elise: the whole place, then the whole try, or a bar of each.
/// </summary>
public class DraftInTurnFacadeTests
{
    private const string Now = """ "now": "2026-12-30T10:00:00Z" """;

    private static (MusicCoreFacade Facade, string Try) Elise(string change)
    {
        var facade = new MusicCoreFacade();
        Json(facade.Open("FurElise.musicxml", File.ReadAllBytes(Path.Combine(AppContext.BaseDirectory, "Import", "MusicXml", "Fixtures", "FurElise.musicxml")), """{"language": "ru"}"""));
        Call(facade, "drafts.add", $$"""{"bars": {"first": 1, "last": 8}, {{Now}}}""");
        return (facade, Call(facade, "drafts.try", $$"""{"draft": "d_0001", {{Now}}, {{change}}}""").GetProperty("variant").GetString()!);
    }

    private static string InTurn(string variant, string by) => $$"""{"draft": "d_0001", "variant": "{{variant}}", "inTurn": "{{by}}"}""";

    private static (string Row, long Onset, long End, long At)[] Turns(JsonElement answer) => [.. answer.GetProperty("turns").EnumerateArray().Select(static turn =>
        (turn.GetProperty("variant").GetString()!, turn.GetProperty("onset").GetInt64(), turn.GetProperty("end").GetInt64(), turn.GetProperty("at").GetInt64()))];

    [Fact]
    public void The_whole_place_sounds_as_written_then_the_whole_try_even_of_another_length()
    {
        (MusicCoreFacade facade, string longer) = Elise("\"rhythm\": \"longer\"");
        long end = Call(facade, "drafts.lanes", """{"draft": "d_0001"}""").GetProperty("written").GetProperty("end").GetInt64();

        JsonElement answer = Call(facade, "drafts.open", InTurn(longer, "whole"));

        Assert.Equal([("v_0001", 0, end, 0), (longer, 0, 2 * end, end)], Turns(answer));
        Assert.True(answer.GetProperty("readOnly").GetBoolean());
    }

    [Fact]
    public void Bar_by_bar_each_bar_sounds_as_written_and_then_in_the_try()
    {
        (MusicCoreFacade facade, string chords) = Elise("\"pattern\": \"leftChords\"");

        (string Row, long Onset, long End, long At)[] turns = Turns(Call(facade, "drafts.open", InTurn(chords, "bars")));

        Assert.Equal(16, turns.Length);
        Assert.Equal([("v_0001", 0, 720, 0), (chords, 0, 720, 720), ("v_0001", 720, 1440, 1440), (chords, 720, 1440, 2160)], turns[..4]);
        Assert.All(turns.Zip(turns.Skip(1)), static pair => Assert.Equal(pair.First.At + pair.First.End - pair.First.Onset, pair.Second.At));
    }

    [Theory]
    [InlineData("\"meter\": [6, 8]")]
    [InlineData("\"rhythm\": \"longer\"")]
    public void Bar_by_bar_is_not_offered_over_other_bars_and_says_why(string change)
    {
        (MusicCoreFacade facade, string other) = Elise(change);

        Assert.False(Call(facade, "drafts.lanes", """{"draft": "d_0001"}""").GetProperty("tries")[0].GetProperty("sameBars").GetBoolean());
        JsonElement refused = Json(facade.Call(1, "drafts.open", InTurn(other, "bars")));
        Assert.Equal("unavailable", refused.GetProperty("error").GetString());
        Assert.StartsWith("Такт за тактом", refused.GetProperty("message").GetString(), StringComparison.Ordinal);
    }

    [Fact]
    public void What_is_only_offered_takes_turns_too_and_is_not_kept()
    {
        (MusicCoreFacade facade, _) = Elise("\"octave\": 1");

        JsonElement answer = Call(facade, "drafts.open", """{"draft": "d_0001", "variant": "offer", "inTurn": "whole", "offer": {"pattern": "leftChords"}}""");

        Assert.Equal(["v_0001", "offer"], Turns(answer).Select(static turn => turn.Row));
        Assert.Single(Call(facade, "drafts.lanes", """{"draft": "d_0001"}""").GetProperty("tries").EnumerateArray());
    }

    [Fact]
    public void What_is_written_is_not_compared_with_itself()
    {
        (MusicCoreFacade facade, _) = Elise("\"octave\": 1");

        Assert.Equal("badRequest", Json(facade.Call(1, "drafts.open", InTurn("v_0001", "whole"))).GetProperty("error").GetString());
    }

    [Fact]
    public void A_note_held_over_a_bar_line_ends_with_its_turn_and_is_struck_again_in_the_next_bars()
    {
        Note held = ImportedNote.Of("a", 60, 0, 1920);
        SourceMusic written = Music([held], new PlaybackTempo(Tick.Zero, 600_000), new PlaybackTempo(new Tick(960), 300_000));
        SourceMusic made = Music([held with { Pitch = new Pitch(72) }]);

        DraftInTurn inTurn = DraftInTurn.Of(("w", written), ("t", made), TurnsBy.Bars, Words.English);

        Assert.Equal([(60, 0, 960), (72, 960, 1920), (60, 1920, 2880), (72, 2880, 3840)], inTurn.Music.Notes.Select(static note => (note.Pitch.MidiNumber, note.Span.Onset.Value, note.Span.End.Value)));
        Assert.Equal(4, inTurn.Music.Notes.Select(static note => note.Id).Distinct().Count());

        // Each turn starts with its row's own tempo there, the default where the row states none.
        Assert.Equal([(0, 600_000), (960, 750_000), (1920, 300_000), (2880, 750_000)], inTurn.Music.Tempos.Select(static tempo => (tempo.At.Value, tempo.MicrosecondsPerQuarter)));
    }

    /// <summary>Two bars of 2/4.</summary>
    private static SourceMusic Music(IReadOnlyList<Note> notes, params PlaybackTempo[] tempos) =>
        new(notes, AssemblyBars.FromMeter(new MeterMap([new MeterChange(Tick.Zero, new TimeSignature(2, 4))], 0), new Tick(1920)), tempos, []);
}