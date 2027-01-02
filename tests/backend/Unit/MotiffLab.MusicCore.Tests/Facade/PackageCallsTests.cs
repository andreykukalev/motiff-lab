using System.Text.Json.Nodes;

using MotiffLab.MusicCore.Facade.Packaged;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Tests.Projects;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Tests.Facade;

/// <summary>The calls on packages (docs/package-file.md, "The calls"): one iPad makes a package, another looks into it, adds it and takes it back.</summary>
public class PackageCallsTests
{
    private static readonly DateTimeOffset s_made = new(2026, 12, 1, 9, 0, 0, TimeSpan.Zero);

    private static readonly byte[] s_sound = [.. Enumerable.Range(0, 300_000).Select(static value => (byte)(value * 7))];

    /// <summary>The files of both iPads by their paths.</summary>
    private readonly Dictionary<string, byte[]> _disk = new(StringComparer.Ordinal) { ["a/nocturne"] = ProjectFile.Write(Nocturne()), ["a/sound.m4a"] = s_sound };

    /// <summary>A scanned PDF with a note of the sender's and a recording kept beside the project file.</summary>
    private static Project Nocturne() => (OriginalOperationsTests.ScannedPdf() with
    {
        Id = "p_sender",
        Metadata = new PieceMetadata("Ноктюрн", "Шопен", ["экзамен"], null),
        Marks = Marks.Empty.AddNote(new MarginNote("n_0001", new TickSpan(new Tick(0), 960), "не спешить", s_made)),
    }).WithOriginal(new PieceOriginal(PieceOriginal.RecordingId, OriginalKind.Audio, "Концерт.m4a", OriginalKept.Device, s_made));

    private sealed class Written(Action<byte[]> keep) : MemoryStream
    {
        protected override void Dispose(bool disposing)
        {
            if (disposing && CanRead)
            {
                keep(ToArray());
            }

            base.Dispose(disposing);
        }
    }

    private JsonObject Call(string name, string request, Func<int, long, bool>? goesOn = null) => JsonNode.Parse(PackageCalls.Call(name, request, new PackageFiles(
        path => _disk.TryGetValue(path, out byte[]? bytes) ? new MemoryStream(bytes, writable: false) : throw new FileNotFoundException(path),
        path => new Written(bytes => _disk[path] = bytes),
        goesOn)))!.AsObject();

    private JsonObject Make(string more = "", Func<int, long, bool>? goesOn = null) => Call("package.make", $$$"""
        {"to": "mail/package", "app": "1.39", "now": "2027-01-12T09:00:00Z", "signature": "Ирина Смирнова", "marks": true{{{more}}},
         "pieces": [{"file": "a/nocturne", "originals": ["src_pdf", "src_rec"], "paths": {"src_rec": "a/sound.m4a"}}]}
        """, goesOn);

    private JsonObject Add(string more = "", Func<int, long, bool>? goesOn = null) =>
        Call("package.add", $$$"""{"file": "mail/package", "folder": "b/ready/", "now": "2027-01-13T09:00:00Z"{{{more}}}}""", goesOn);

    private static string Library(string file, Project project) =>
        $$""", "library": [{"id": "p_other", "file": "missing", "keys": ["abc"]}, {"id": "{{project.Id}}", "file": "{{file}}", "keys": [{{string.Join(',', SamePiece.Keys(project, fromBytes: true).Select(static key => $"\"{key}\""))}}]}]""";

    /// <summary>The same notes on the other iPad, with the musician's own title.</summary>
    private string Mine()
    {
        Project mine = OriginalOperationsTests.ScannedPdf() with { Id = "p_mine", Metadata = new PieceMetadata("Моё", null, null, null) };
        _disk["b/mine"] = ProjectFile.Write(mine);
        return Library("b/mine", mine);
    }

    [Fact]
    public void A_package_made_says_what_is_in_it_and_so_does_a_look_into_it()
    {
        JsonObject made = Make();

        Assert.Equal(("Ирина Смирнова", "another", "1.39"), ((string?)made["signature"], (string?)made["for"], (string?)made["app"]));
        JsonNode piece = made["pieces"]![0]!;
        Assert.Equal(("Ноктюрн", "Шопен", true, true, 2), ((string?)piece["title"], (string?)piece["composer"], (bool)piece["notes"]!, (bool)piece["marks"]!, piece["files"]!.AsArray().Count));
        Assert.Equal(["pdf", "audio"], made["files"]!.AsArray().Select(static file => (string?)file!["kind"]));
        Assert.Equal(made.ToJsonString(), Call("package.look", """{"file": "mail/package"}""").ToJsonString());
    }

    [Fact]
    public void A_new_piece_is_made_ready_with_its_sound_apart_and_the_library_is_not_written()
    {
        Make();
        HashSet<string> before = [.. _disk.Keys];

        JsonNode piece = Add()["pieces"]![0]!;

        Assert.Equal(("Ноктюрн", true), ((string?)piece["title"], (bool)piece["new"]!));
        Project added = ProjectFile.Read(_disk[(string)piece["file"]!]);
        Assert.Equal(((string?)piece["id"], (string?)piece["layer"]), (added.Id, added.Received[0].Id));
        Assert.Equal(OriginalOperationsTests.s_pdf, added.Document);
        JsonNode sound = Assert.Single(piece["sounds"]!.AsArray())!;
        Assert.Equal(("src_rec", "Концерт.m4a"), ((string?)sound["original"], (string?)sound["name"]));
        Assert.Equal(s_sound, _disk[(string)sound["file"]!]);
        Assert.All(_disk.Keys.Except(before), static path => Assert.StartsWith("b/ready/", path, StringComparison.Ordinal));
    }

    [Fact]
    public void A_piece_that_is_here_takes_only_the_marks_and_gives_them_back()
    {
        Make();
        string library = Mine();
        byte[] mine = _disk["b/mine"];

        Assert.Equal("p_mine", (string?)Call("package.look", $$$"""{"file": "mail/package"{{{library}}}}""")["pieces"]![0]!["here"]);
        JsonNode piece = Add(library)["pieces"]![0]!;

        Assert.Equal(("p_mine", false, "Моё", 0), ((string?)piece["id"], (bool)piece["new"]!, (string?)piece["title"], piece["sounds"]!.AsArray().Count));
        Assert.Equal(mine, _disk["b/mine"]);
        string changed = (string)piece["file"]!;
        JsonArray back = Call("package.unmark", $$"""{"folder": "b/back", "pieces": [{"file": "{{changed}}", "layer": "{{piece["layer"]}}"}, {"file": "b/mine", "layer": "rm_gone"}]}""")["files"]!.AsArray();
        Assert.Equal(mine, _disk[(string)back[0]!]);
        Assert.Null(back[1]);
    }

    [Fact]
    public void Two_pieces_of_a_package_that_are_one_piece_here_both_leave_their_marks()
    {
        const string piece = """{"file": "a/nocturne", "originals": ["src_pdf"]}""";
        Call("package.make", $$"""{"to": "mail/package", "app": "1.39", "signature": "Ирина Смирнова", "marks": true, "pieces": [{{piece}}, {{piece}}]}""");

        JsonArray pieces = Add(Mine())["pieces"]!.AsArray();

        Project last = ProjectFile.Read(_disk[(string)pieces[1]!["file"]!]);
        Assert.Equal(pieces.Select(static each => (string?)each!["layer"]), last.Received.Select(static layer => layer.Id));
        Assert.Equal(2, last.Received.Count);
    }

    [Fact]
    public void Copies_are_new_pieces_beside_the_ones_that_are_here()
    {
        Make();

        JsonNode piece = Add(Mine() + """, "copies": true""")["pieces"]![0]!;

        Assert.True((bool)piece["new"]!);
        Assert.NotEqual("p_mine", (string?)piece["id"]);
    }

    [Fact]
    public void A_piece_here_that_a_later_build_saved_stays_as_it_is()
    {
        Make();
        string library = Mine();
        _disk["b/mine"] = System.Text.Encoding.UTF8.GetBytes(System.Text.Encoding.UTF8.GetString(_disk["b/mine"]).Replace($"\"version\": {ProjectFile.Version}", $"\"version\": {ProjectFile.Newest + 1}", StringComparison.Ordinal));

        JsonNode piece = Add(library)["pieces"]![0]!;

        Assert.Equal(("p_mine", false), ((string?)piece["id"], (bool)piece["new"]!));
        Assert.Null(piece["file"]);
        Assert.Null(piece["layer"]);
    }

    [Fact]
    public void Recordings_left_out_for_want_of_space_are_described_and_not_written()
    {
        string sha = (string)Make()["files"]![1]!["sha256"]!;

        JsonNode piece = Add($$""", "leave": ["{{sha}}"]""")["pieces"]![0]!;

        Assert.Empty(piece["sounds"]!.AsArray());
        Assert.Equal(sha, ProjectFile.Read(_disk[(string)piece["file"]!]).FindOriginal(PieceOriginal.RecordingId)?.Sha256);
    }

    [Fact]
    public void Progress_is_told_in_bytes_and_pieces_and_the_musician_stops_it()
    {
        List<(int Pieces, long Bytes)> told = [];
        Make(goesOn: (pieces, bytes) =>
        {
            told.Add((pieces, bytes));
            return true;
        });

        Assert.Equal((1, s_sound.Length + OriginalOperationsTests.s_pdf.Length), told[^1]);
        Assert.Equal("stopped", (string?)Add(goesOn: static (_, _) => false)["error"]);
        Assert.Equal("stopped", (string?)Make(goesOn: static (_, _) => false)["error"]);
    }

    [Fact]
    public void My_own_files_go_without_their_pieces()
    {
        JsonObject made = Make(""", "for": "self", "onlyFiles": true""");

        Assert.Empty(made["pieces"]!.AsArray());
        Assert.Equal(2, made["files"]!.AsArray().Count);
        Assert.Null(made["signature"]);
    }

    /// <summary>The piece came by itself, saved online, with no PDF and no sound; a layer of someone's marks is on it already.</summary>
    [Fact]
    public void My_own_files_find_their_piece_by_their_content_and_change_nothing_else_in_it()
    {
        string[] shas = [.. Make(""", "for": "self", "onlyFiles": true""")["files"]!.AsArray().Select(static file => (string)file!["sha256"]!)];
        Project here = ProjectFile.Read(_disk["a/nocturne"]).ForOnline()!;
        here = here.WithOriginal(here.FindOriginal(PieceOriginal.RecordingId)! with { Sha256 = shas[1] }) with
        {
            Received = [new ReceivedMarks("rm_1", "Ирина Смирнова", s_made, here.NotesId) { Marks = here.Marks }],
        };
        _disk["b/here"] = ProjectFile.Write(here);
        string library = $$""", "library": [{"id": "p_sender", "file": "b/here", "missing": ["{{shas[0]}}", "{{shas[1]}}"]}, {"id": "p_other", "file": "nowhere", "missing": ["abc"]}]""";

        Assert.Equal(["p_sender"], Call("package.look", $$$"""{"file": "mail/package"{{{library}}}}""")["fills"]!.AsArray().Select(static id => (string?)id));
        JsonNode piece = Assert.Single(Add(library)["pieces"]!.AsArray())!;

        Assert.Equal(("p_sender", false), ((string?)piece["id"], (bool)piece["new"]!));
        Assert.Null(piece["layer"]);
        Project filled = ProjectFile.Read(_disk[(string)piece["file"]!]);
        Assert.Equal(OriginalOperationsTests.s_pdf, filled.Document);
        Assert.Equal(ProjectFile.Write(here), ProjectFile.Write(filled.ForOnline()!));
        Assert.Equal(s_sound, _disk[(string)Assert.Single(piece["sounds"]!.AsArray())!["file"]!]);
    }

    [Fact]
    public void Someone_elses_package_fills_no_piece_it_does_not_bring()
    {
        string sha = (string)Make()["files"]![0]!["sha256"]!;
        string library = $$""", "library": [{"id": "p_other", "file": "nowhere", "missing": ["{{sha}}"]}]""";

        Assert.Null(Call("package.look", $$$"""{"file": "mail/package"{{{library}}}}""")["fills"]);
    }

    [Theory]
    [InlineData("package.look", """{"file": "a/sound.m4a"}""", "notAPackage")]
    [InlineData("package.look", """{"file": "nowhere"}""", "files")]
    [InlineData("package.look", "{}", "badRequest")]
    [InlineData("package.make", """{"to": "x", "app": "1.39", "now": "2027-01-12T09:00:00Z"}""", "badRequest")]
    [InlineData("package.send", "{}", "unknownCall")]
    public void What_cannot_be_done_is_answered_by_its_reason(string name, string request, string reason) => Assert.Equal(reason, (string?)Call(name, request)["error"]);

    [Fact]
    public void A_package_cut_short_is_damaged()
    {
        Make();
        _disk["mail/package"] = _disk["mail/package"][..^40];

        Assert.Equal("damaged", (string?)Add()["error"]);
    }
}