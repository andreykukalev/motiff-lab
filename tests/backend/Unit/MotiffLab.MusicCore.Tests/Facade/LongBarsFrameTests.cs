using System.Globalization;
using System.Text;
using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Export;
using MotiffLab.MusicCore.Facade;
using MotiffLab.MusicCore.Import;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>
/// A recording written on the bars of Notes whose bars no player can pick: the first printed longer than its signature
/// (decision record 0047), or 12/8. The piece is saved and opened again, and a file from before version 27 names the bars
/// as they are printed.
/// </summary>
public class LongBarsFrameTests
{
    /// <summary>Notes with bars of these quarters each, every beat another pitch, in the signature.</summary>
    private static byte[] Notes(string beats, string beatType, params int[] quarters)
    {
        var xml = new StringBuilder("<score-partwise version=\"4.0\"><part-list><score-part id=\"P1\"><part-name>Piano</part-name></score-part></part-list><part id=\"P1\">");
        int note = 0;
        for (int bar = 0; bar < quarters.Length; bar++)
        {
            xml.Append(CultureInfo.InvariantCulture, $"<measure number=\"{bar + 1}\">");
            if (bar == 0)
            {
                xml.Append(CultureInfo.InvariantCulture, $"<attributes><divisions>1</divisions><time><beats>{beats}</beats><beat-type>{beatType}</beat-type></time></attributes>");
            }

            for (int beat = 0; beat < quarters[bar]; beat++, note++)
            {
                xml.Append(CultureInfo.InvariantCulture, $"<note><pitch><step>{"CDEFGAB"[note * 5 % 7]}</step><octave>{3 + (note * 3 % 4)}</octave></pitch><duration>1</duration><type>quarter</type></note>");
            }

            xml.Append("</measure>");
        }

        return Encoding.UTF8.GetBytes(xml.Append("</part></score-partwise>").ToString());
    }

    private static JsonNode Call(MusicCoreFacade facade, string name, string request)
    {
        JsonNode answer = JsonNode.Parse(facade.Call(1, name, request))!;
        Assert.Null(answer["error"]);
        return answer;
    }

    /// <summary>The piece of these notes with a recording of them, played as printed, written on their bars, as the app saves it.</summary>
    private static byte[] Saved(byte[] notes)
    {
        ImportedPiece piece = PieceImporter.Import("notes.musicxml", notes).Piece!;
        string midi = Convert.ToBase64String(MidiExporter.Export(piece.Notes, [], piece.Meter, "played"));
        var facade = new MusicCoreFacade();
        facade.Open("notes.musicxml", notes, """{"language": "en"}""");
        Call(facade, "sources.original.add", """{"kind": "audio", "fileName": "Live.m4a", "kept": "device", "now": "2026-12-02T10:00:00Z"}""");
        JsonNode heard = Call(facade, "sources.notes.hear", $$"""{"original": "src_rec", "engine": "transkun", "milliseconds": 40000, "parts": [{"index": 0, "midi": "{{midi}}"}], "tempo": "live", "reference": "n_1", "now": "2026-12-02T10:01:00Z"}""");
        Assert.True(heard["frame"]!["applied"]!.GetValue<bool>());
        return Encoding.UTF8.GetBytes(facade.Call(1, "project.save"));
    }

    [Theory]
    [InlineData("4", "4", new[] { 6, 4, 4, 4, 4 })]
    [InlineData("12", "8", new[] { 6, 6, 6, 6 })]
    public void A_recording_on_bars_no_player_can_pick_is_saved_and_opened_again(string beats, string beatType, int[] quarters)
    {
        byte[] file = Saved(Notes(beats, beatType, quarters));

        Project saved = ProjectFile.Read(file);

        BarGrid bars = saved.Sources.Notes.Single().Transcription!.Bars!;
        Assert.Equal(Enumerable.Range(1, quarters.Length).Select(static bar => (int?)bar), bars.Reference!.Numbers.Select(static number => number.Printed));
        Assert.Equal(quarters[0] * CanonicalTime.TicksPerQuarter, bars.Signature.BarTicks);
        Assert.Equal(GoldenText(file), GoldenText(ProjectFile.Write(saved)));

        static string GoldenText(byte[] json) => JsonNode.Parse(json)!.ToJsonString();
    }

    /// <summary>Before version 27 the second bar, of six quarters, was counted as bars 2 and 3: the frame names the Notes' bars by the printed numbers.</summary>
    [Fact]
    public void The_bars_a_frame_names_are_the_printed_ones_in_a_file_from_before()
    {
        JsonObject file = JsonNode.Parse(Saved(Notes("4", "4", 4, 6, 4, 4, 4)))!.AsObject();
        JsonObject kept = file["notes"]!.AsArray().Single(static notes => notes!["frameReference"] is not null)!["frameReference"]!.AsObject();
        Assert.Equal([1, 2, 3, 4, 5], kept["numbers"]!.AsArray().Select(static number => number!.GetValue<int>()));
        file["version"] = 26;
        kept["numbers"] = new JsonArray(1, 2, 4, new JsonArray(5, 1), 6);

        Project opened = ProjectFile.Read(Encoding.UTF8.GetBytes(file.ToJsonString()));

        Assert.Equal([new(1), new(2), new(3), new(4, 1), new GridBarNumber(5)], opened.Sources.Notes.Single().Transcription!.Bars!.Reference!.Numbers);
    }

    /// <summary>The two parts of one bar in such a file are no jump in the Notes; the same bar played again is.</summary>
    [Fact]
    public void The_parts_of_one_bar_are_no_jump_in_the_Notes()
    {
        var heard = ProjectFile.Read(Saved(Notes("4", "4", 4, 4, 4, 4, 4))).Sources.Notes.Single().Transcription!;
        BarGrid grid = heard.Bars!;
        BeatPlaces even = new(480, 0, [0], 480), dotted = new(480, 0, [0, 360], 120);
        ImportedPiece Piece(params BeatPlaces[] places) => PieceImporter.Import("notes.musicxml", Notes("4", "4", 4, 4, 4, 4, 4)).Piece! with
        {
            Bars = grid with { Reference = new GridReference("Notes", grid.Reference!.Anchors, [new(1), new(2), new(2), new(3), new(4)]) { Places = places } },
        };
        int Jumps(ImportedPiece piece) => CheckFlag.FromTranscription(heard with { Bars = piece.Bars }, [], piece).Count(static flag => flag.Reason == CheckReason.ReferenceJump);

        Assert.Equal(0, Jumps(Piece(even, even, dotted, even, even)));
        Assert.Equal(1, Jumps(Piece(even, even, even, even, even)));
    }
}