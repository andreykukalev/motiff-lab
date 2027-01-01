using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Export;
using MotiffLab.MusicCore.Guitar;
using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Drafts;

using static MotiffLab.MusicCore.Tests.Projects.Drafts.DraftFixtures;

namespace MotiffLab.MusicCore.Tests.Projects.Drafts;

/// <summary>
/// The guitar draft (decision record 0038, section 8; version 1.9 я-2): the engine's places kept, the player's «другая
/// струна» as steps over them, only to a place the version lists, undone as any step and joined in the sync.
/// </summary>
public class GuitarDraftTests
{
    private static readonly GuitarRequest s_bass = new(GuitarLevel.MelodyAndBass, 2, FingeringStrategy.Comfortable);

    /// <summary>Two bars of the drafts' score (four quarters over a whole-note bass) as a guitar draft «Мелодия и бас», capo on 2.</summary>
    internal static Draft Guitar(int bars = 2) =>
        GuitarDraft.Start(Draft.Start("d_1", "Гитара · мелодия и бас", At, "pl_1", Variant("v_1", Score(bars), 1, bars)), s_bass, GuitarInstrument.Standard);

    /// <summary>The first note with another place to go, and that place.</summary>
    internal static (FrettedNote Note, FretPosition To) Movable(Draft draft, string? besides = null)
    {
        FrettedNote note = GuitarDraft.Of(draft).Version.Notes.First(each => each.Alternatives.Count > 0 && each.Note.Id != besides);
        return (note, note.Alternatives[0]);
    }

    [Fact]
    public void A_new_guitar_draft_keeps_where_the_engine_placed_each_note_and_reads_as_the_engines_version()
    {
        Draft draft = Guitar();
        GuitarDraftVersion read = GuitarDraft.Of(draft);
        GuitarVersion engine = GuitarVersion.Of(read.Score.Music.Notes, read.Score.Music.Meter, MusicalKey.CMajor, s_bass);

        DraftGuitar guitar = draft.Guitar!;
        Assert.Equal((2, false, GuitarLevel.MelodyAndBass, FingeringStrategy.Comfortable), (guitar.Capo, guitar.CapoChosen, guitar.Level, guitar.Strategy));
        Assert.Equal(engine.Notes.Select(note => (note.Note.Id, note.Position)), guitar.Positions.Select(place => (place.Note, place.Position)));
        Assert.Equal(engine.Notes.Select(note => (note.Note.Id, note.Position, string.Join(",", note.Alternatives))), read.Version.Notes.Select(note => (note.Note.Id, note.Position, string.Join(",", note.Alternatives))));
        Assert.Empty(read.Version.Chosen!);
        Assert.All(read.Version.Bass, note => Assert.Equal(Provenance.Inferred, note.Note.Attribution.Provenance));
    }

    [Fact]
    public void The_same_draft_gives_the_same_version_and_the_same_start_the_same_file()
    {
        Draft one = Guitar();
        Draft other = Guitar();

        Assert.Equal(Written(one), Written(other));
        Assert.Equal(Describe(GuitarDraft.Of(one).Version), Describe(GuitarDraft.Of(other).Version));
    }

    [Fact]
    public void Another_string_is_a_step_of_the_players_that_puts_the_note_there_and_undo_takes_it_back()
    {
        Draft draft = Guitar();
        (FrettedNote note, FretPosition to) = Movable(draft);

        Draft moved = GuitarDraft.Moved(draft, note.Note.Id, to, At.AddMinutes(1));

        DraftString step = Assert.IsType<DraftString>(Assert.Single(moved.Steps));
        Assert.Equal((1, "pl_1", note.Note.Id, to, null), (step.Number, step.Place, step.Note, step.Position, step.Origin));
        GuitarVersion version = GuitarDraft.Of(moved).Version;
        Assert.Equal(to, version.Notes.Single(each => each.Note.Id == note.Note.Id).Position);
        Assert.Equal([note.Note.Id], version.Chosen!);
        // The place the engine chose is one of the other places now.
        Assert.Contains(note.Position, version.Notes.Single(each => each.Note.Id == note.Note.Id).Alternatives);
        PlacedFact chosen = Assert.Single(version.Facts(GuitarDraft.Of(moved).Score.Music.Meter, Words.English), fact => fact.Id == "guitar.chosen");
        Assert.Equal("1 note is on the string you chose: bar 1.", chosen.Text);
        Assert.Equal(note.Position, GuitarDraft.Of(moved.Undone()).Version.Notes.Single(each => each.Note.Id == note.Note.Id).Position);
    }

    [Fact]
    public void A_place_the_version_does_not_list_is_refused_and_the_draft_does_not_change()
    {
        Draft draft = Guitar();
        GuitarVersion version = GuitarDraft.Of(draft).Version;
        // A place that does not sound the note, and one that sounds it but leaves the hand an impossible stretch.
        FrettedNote first = version.Notes[0];
        FretPosition silent = new(first.Position.String, first.Position.Fret + 1);
        (FrettedNote note, FretPosition far) = version.Notes
            .SelectMany(each => GuitarInstrument.Standard.Positions(each.Line.Pitch, version.Capo).Where(place => place != each.Position && !each.Alternatives.Contains(place)).Select(place => (each, place)))
            .First();

        Assert.Throws<ArgumentOutOfRangeException>(() => GuitarDraft.Moved(draft, first.Note.Id, silent, At));
        Assert.Throws<ArgumentOutOfRangeException>(() => GuitarDraft.Moved(draft, note.Note.Id, far, At));
        Assert.Throws<ArgumentException>(() => GuitarDraft.Moved(draft, first.Note.Id, first.Position, At));
        Assert.Throws<KeyNotFoundException>(() => GuitarDraft.Moved(draft, "v_1.none", far, At));
        Assert.Throws<InvalidOperationException>(() => GuitarDraft.Of(Draft.Start("d_2", "Черновик", At, "pl_1", Variant("v_1", Score(2), 1, 2))));
    }

    [Fact]
    public void The_drafts_places_win_over_the_engines_and_a_place_that_no_longer_sounds_the_note_falls_back_to_the_engines()
    {
        Draft draft = Guitar();
        (FrettedNote note, FretPosition to) = Movable(draft);
        // As a later engine would place it otherwise: the draft keeps the place it chose then.
        DraftGuitar kept = Placing(draft.Guitar!, note.Note.Id, to);
        DraftGuitar wrong = Placing(draft.Guitar!, note.Note.Id, new FretPosition(to.String, 0));

        GuitarVersion version = GuitarDraft.Of(draft with { Guitar = kept }).Version;

        Assert.Equal(to, version.Notes.Single(each => each.Note.Id == note.Note.Id).Position);
        Assert.Empty(version.Chosen!);
        Assert.Equal(note.Position, GuitarDraft.Of(draft with { Guitar = wrong }).Version.Notes.Single(each => each.Note.Id == note.Note.Id).Position);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public void Two_copies_that_put_other_notes_on_other_strings_are_joined_with_both_steps(bool named)
    {
        GuitarName? given = named ? new GuitarName(GuitarLevel.MelodyAndBass, null, null) : null;
        Project before = Piece(Guitar() with { Given = given });
        (FrettedNote one, FretPosition oneTo) = Movable(before.Drafts[0]);
        (FrettedNote two, FretPosition twoTo) = Movable(before.Drafts[0], besides: one.Note.Id);
        Project mine = before.ChangeDraft("d_1", draft => GuitarDraft.Moved(draft, one.Note.Id, oneTo, At.AddMinutes(2)));
        Project theirs = before.ChangeDraft("d_1", draft => GuitarDraft.Moved(draft, two.Note.Id, twoTo, At.AddMinutes(1)));

        MergedProject merged = ProjectMerge.Merged(mine, theirs, before)!;

        Assert.NotNull(merged);
        Assert.Empty(merged.Conflicts);
        Draft joined = merged.Project.Drafts.Single();
        Assert.Equal([(1, one.Note.Id), (2, two.Note.Id)], joined.Steps.Cast<DraftString>().Select(step => (step.Number, step.Note)));
        Assert.Equal((3, given), (joined.Next, joined.Given));
        GuitarVersion version = GuitarDraft.Of(joined).Version;
        Assert.Equal((oneTo, twoTo), (version.Notes.Single(each => each.Note.Id == one.Note.Id).Position, version.Notes.Single(each => each.Note.Id == two.Note.Id).Position));
    }

    [Fact]
    public void Two_copies_that_put_one_note_on_different_strings_are_a_conflict_the_copy_saved_last_wins()
    {
        Project before = Piece(Guitar());
        (FrettedNote note, FretPosition to) = Movable(before.Drafts[0]);
        FretPosition other = note.Alternatives.Count > 1 ? note.Alternatives[1] : note.Position;
        Project mine = before.ChangeDraft("d_1", draft => GuitarDraft.Moved(draft, note.Note.Id, to, At.AddMinutes(2)));
        Project theirs = before.ChangeDraft("d_1", draft => other == note.Position ? draft.Renamed("Другое имя") : GuitarDraft.Moved(draft, note.Note.Id, other, At.AddMinutes(1)));

        MergedProject merged = ProjectMerge.Merged(mine, theirs, before)!;

        Assert.Equal(new MergeConflict("workspace.drafts", "d_1"), Assert.Single(merged.Conflicts));
        Assert.Equal(Written(mine.Drafts[0]), Written(merged.Project.Drafts[0]));
    }

    [Fact]
    public void Two_copies_whose_strings_cannot_be_played_together_are_a_conflict_the_copy_saved_last_wins()
    {
        // E4 G4 C5 E5 over C3, no capo: the first note up to the 9th fret of string 3 is listed with the bass where it is,
        // and the bass to the 3rd fret of string 5 with the first note where it is, but not both: the hand cannot reach.
        SourceMusic score = Score(2, _ => [64, 67, 72, 76]);
        Project before = Piece(GuitarDraft.Start(Draft.Start("d_1", "Гитара · мелодия и бас", At, "pl_1", Variant("v_1", score, 1, 2)), s_bass with { Capo = 0 }, GuitarInstrument.Standard));
        Project mine = before.ChangeDraft("d_1", draft => GuitarDraft.Moved(draft, "v_1.n0r0", new FretPosition(3, 9), At.AddMinutes(2)));
        Project theirs = before.ChangeDraft("d_1", draft => GuitarDraft.Moved(draft, "v_1.n0l", new FretPosition(5, 3), At.AddMinutes(1)));

        MergedProject merged = ProjectMerge.Merged(mine, theirs, before)!;

        Assert.Equal(new MergeConflict("workspace.drafts", "d_1"), Assert.Single(merged.Conflicts));
        Assert.Equal(Written(mine.Drafts[0]), Written(merged.Project.Drafts[0]));
    }

    /// <summary>A piece of the drafts' score with <paramref name="draft"/>.</summary>
    internal static Project Piece(Draft draft)
    {
        SourceMusic score = Score(2);
        byte[] midi = MidiExporter.Export(score.Notes, score.Tempos, score.Meter, "Etude");
        return Project.Create("p_7a1b2c3d4e5f40718293a4b5c6d7e8f9", "Etude.mid", midi, At).WithNewDraft(draft);
    }

    private static DraftGuitar Placing(DraftGuitar guitar, string note, FretPosition at) =>
        new(guitar.Instrument, guitar.Capo, guitar.CapoChosen, guitar.Level, guitar.Strategy, [.. guitar.Positions.Select(place => place.Note == note ? place with { Position = at } : place)]);

    private static string Written(Draft draft) => System.Text.Encoding.UTF8.GetString(ProjectFile.Write(Piece(draft)));

    private static string Describe(GuitarVersion version) =>
        string.Join("; ", version.Notes.Select(note => $"{note.Note.Id} {note.Position} [{string.Join(",", note.Alternatives)}]"));
}