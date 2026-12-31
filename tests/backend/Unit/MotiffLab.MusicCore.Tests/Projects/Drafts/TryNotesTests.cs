using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.Drafts;

using static MotiffLab.MusicCore.Tests.Projects.Drafts.DraftFixtures;

namespace MotiffLab.MusicCore.Tests.Projects.Drafts;

/// <summary>The notes of a try changed by hand (build 1.37, #1147), over two bars of quarters above a whole note.</summary>
public class TryNotesTests
{
    private static readonly SourceMusic s_start = Score(2);

    private static readonly TryRecipe s_as = new("v_1");

    private static TryNotes Notes(TryRecipe recipe) => TryNotes.Of(recipe, s_start, Words.English);

    private static Note Made(TryRecipe recipe, string id) => TryMusic.Of(s_start, recipe, Words.English).Notes.Single(note => note.Id == id);

    [Fact]
    public void A_note_changed_by_hand_moves_on_with_the_octave_and_key_chosen_after_it()
    {
        TryRecipe up = s_as with { Edits = Notes(s_as).Change("n0r1", 75, Quarter + 120, 240) };
        TryRecipe moved = up with { Octave = 1, Semitones = 2 };

        Assert.Equal((75, Quarter + 120, 240L), Face(Made(up, "n0r1")));
        Assert.Equal((89, Quarter + 120, 240L), Face(Made(moved, "n0r1")));
        // In the try moved, the pitch asked for is the one heard, and what was there before is told as it would sound.
        TryRecipe again = moved with { Edits = Notes(moved).Change("n0r1", 90, null, null) };
        Assert.Equal((90, Quarter + 120, 240L), Face(Made(again, "n0r1")));
        TryNoteChange change = Assert.Single(Notes(again).Changed());
        Assert.Equal(("n0r1", (88, Quarter, Quarter), false), (change.Id, Face(change.Was!), change.Removed));
    }

    [Fact]
    public void A_note_put_back_where_it_was_is_not_changed_and_one_added_and_removed_is_not_told()
    {
        TryRecipe there = s_as with { Edits = Notes(s_as).Change("n0r0", 70, null, null) };
        TryRecipe back = there with { Edits = Notes(there).Change("n0r0", 72, null, null) };
        TryRecipe added = back with { Edits = Notes(back).Add(null, 0, 120, out string id) };
        TryRecipe gone = added with { Edits = Notes(added).Remove(id) };
        TryRecipe without = gone with { Edits = Notes(gone).Remove("n1l") };

        Assert.Empty(Notes(back).Changed());
        Assert.Equal((id, null, false), Told(Assert.Single(Notes(added).Changed())));
        Assert.Empty(Notes(gone).Changed());
        Assert.Equal(("n1l", 48, true), Told(Assert.Single(Notes(without).Changed())));
    }

    [Fact]
    public void A_note_added_stands_on_a_free_key_near_what_sounds_in_that_hand()
    {
        // Over the 74 of beat 2; the key above it is free.
        TryRecipe added = s_as with { Edits = Notes(s_as).Add(null, Quarter + 120, 120, out string id) };

        Note note = Made(added, id);
        Assert.Equal((75, Quarter + 120, 120L), Face(note));
        Assert.Equal((Hand.Right, 0, 72), (note.Hand!.Value, note.Track, note.Velocity));
        Assert.Equal(Hand.Left, Made(s_as with { Edits = Notes(s_as).Add(50, 0, 120, out string low) }, low).Hand!.Value);
    }

    [Fact]
    public void A_note_added_on_a_step_starts_at_its_line_before_the_cursor_and_ends_with_the_place()
    {
        long end = s_start.End.Value;

        Assert.Equal((Quarter + 120, 120L), Added(Quarter + 239, 120));
        Assert.Equal((0L, 160L), Added(-5, 160));
        Assert.Equal((end - 120, 120L), Added(end, 120));
    }

    private static (long Onset, long Length) Added(long at, long step)
    {
        Note note = Made(s_as with { Edits = Notes(s_as).AddOnStep(at, step, out string id) }, id);
        return (note.Span.Onset.Value, note.Span.Duration);
    }

    [Fact]
    public void A_note_leaves_neither_the_keyboard_nor_the_place()
    {
        long end = s_start.End.Value;

        Assert.Equal("A note would leave the piano's keyboard.", Assert.Throws<InvalidOperationException>(() => Notes(s_as).Change("n0r0", 109, null, null)).Message);
        Assert.Throws<InvalidOperationException>(() => Notes(s_as with { Octave = 3 }).Change("n0r0", 21, null, null));
        Assert.Throws<InvalidOperationException>(() => Notes(s_as).Change("n0r0", null, end, null));
        Assert.Throws<InvalidOperationException>(() => Notes(s_as).Change("n1r3", null, null, Quarter + 1));
        Assert.Throws<InvalidOperationException>(() => Notes(s_as).Add(60, -120, 120, out _));
        Assert.ThrowsAny<ArgumentException>(() => Notes(s_as).Change("n0r0", null, null, 0));
        Assert.ThrowsAny<ArgumentException>(() => Notes(s_as).Remove("nobody"));
    }

    [Fact]
    public void A_pattern_or_rhythm_that_would_lose_a_change_by_hand_is_refused_and_one_that_keeps_it_is_not()
    {
        TryRecipe left = s_as with { Edits = Notes(s_as).Change("n0r1", 75, null, null) };
        TryOffers offers = new(left, s_start, Words.Russian);

        Assert.Contains("изменили руками", offers.Rhythms().Single(static offer => offer.Change == TryRhythm.Later).Reason!);
        Assert.Null(offers.Rhythms().Single(static offer => offer.Change == TryRhythm.OtherMeter).Reason);
        Assert.Null(offers.Patterns().Single(static offer => offer.Change == TryPattern.BassOctaves).Reason);
        Assert.Null(offers.RhythmOnly().Reason);
        Assert.Contains("Только ритм", Assert.Throws<InvalidOperationException>(() => TryNotes.Of(left with { RhythmOnly = true }, s_start, Words.Russian)).Message);
    }

    [Fact]
    public void A_note_put_in_is_never_left_past_the_end_or_at_another_beat()
    {
        long end = s_start.End.Value;
        TryRecipe added = s_as with { Edits = Notes(s_as).Add(null, end - Quarter, 120, out string id) };
        static string? Why(TryRecipe recipe, TryRhythm rhythm) => new TryOffers(recipe, s_start, Words.Russian).Rhythms().Single(offer => offer.Change == rhythm).Reason;

        Assert.Contains("изменили руками", Why(added, TryRhythm.Shorter)!);
        Assert.Contains("изменили руками", Why(added, TryRhythm.Longer)!);
        Assert.Null(Why(added with { Edits = Notes(added).Remove(id) }, TryRhythm.Longer));
        Assert.Throws<InvalidOperationException>(() => TryMusic.Of(s_start, added with { Rhythm = TryRhythm.Shorter }, Words.English));

        TryRecipe slow = s_as with { Rhythm = TryRhythm.Longer };
        slow = slow with { Edits = Notes(slow).Add(null, end + Quarter, 120, out _) };
        Assert.Contains("изменили руками", Why(slow, TryRhythm.AsWritten)!);
    }

    [Fact]
    public void A_note_that_rang_past_the_end_can_be_put_back_after_it_was_shortened()
    {
        Note last = s_start.Notes.Single(static note => note.Id == "n1r3");
        SourceMusic rings = s_start with { Notes = [.. s_start.Notes.Select(note => note == last ? note with { Span = new(note.Span.Onset, Quarter * 2) } : note)] };
        TryRecipe shorter = s_as with { Edits = TryNotes.Of(s_as, rings, Words.English).Change("n1r3", null, null, 120) };
        TryRecipe back = shorter with { Edits = TryNotes.Of(shorter, rings, Words.English).Change("n1r3", null, null, Quarter * 2) };

        Assert.Empty(TryNotes.Of(back, rings, Words.English).Changed());
        Assert.Equal("", TryLabels.Changes(back, rings, Words.English));
        Assert.Equal("notes changed by you", TryLabels.Changes(shorter, rings, Words.English));
    }

    [Fact]
    public void The_changes_come_back_from_the_file_as_they_were()
    {
        TryRecipe made = s_as with { Pattern = TryPattern.BassOctaves };
        made = made with { Edits = Notes(made).Change("n0r1", 75, Quarter + 60, 240) };
        made = made with { Edits = Notes(made).Remove("n1r0") };
        made = made with { Edits = Notes(made).Add(80, 0, 120, out _) };
        static DraftVariant Variant(NotesProvenance provenance) => new("v_2", At, new DraftSource("n_1", Bars(1, 2)), provenance, s_start);

        Assert.Equal(made, TryRecipe.Of(Variant(made.Provenance(At))));
        // One this build cannot read is a try of a later build: it is shown and never changed.
        NotesProvenance damaged = made.Provenance(At) with { ParamsJson = """{"try": {"from": "v_1", "edits": [{"noteId": 3}]}}""" };
        Assert.True(TryRecipe.IsTry(Variant(damaged)));
        Assert.Null(TryRecipe.Of(Variant(damaged)));
    }

    private static (int Pitch, long Onset, long Length) Face(Note note) => (note.Pitch.MidiNumber, note.Span.Onset.Value, note.Span.Duration);

    private static (string Id, int? Was, bool Removed) Told(TryNoteChange change) => (change.Id, change.Was?.Pitch.MidiNumber, change.Removed);
}