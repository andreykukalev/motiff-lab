using System.Text.Json;

using MotiffLab.MusicCore.Analysis;
using MotiffLab.MusicCore.Assembly;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.Drafts;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Assistant.Drafts;

/// <summary>
/// The assistant's tools for a new try of a draft's place (brief 4.10.25; canvas B-53, DR-14): it picks a pattern of the
/// app's or a change of the panel «Изменить пробу», music-core makes the notes, and the try stands in the draft only when
/// the musician puts it (<see cref="DraftProposal.Try"/>). The same changes the musician's own taps make.
/// </summary>
internal static class TryTools
{
    private static readonly string[] s_meters = ["2/4", "3/4", "4/4", "3/8", "6/8", "9/8", "12/8"];

    internal static IEnumerable<AssistantTool> All()
    {
        yield return new AssistantTool(
            "place.accompaniment",
            ToolKind.ProposeDraft,
            "Proposes a new try of the place: an accompaniment music-core builds by a pattern of its own on the place's chords, a bar of the pattern for each bar of the place, the bars without a named chord silent. Boogie, stride and backbeat (chords on 2 and 4) go in 4/4, alberti in the place's meter. The musician hears it and puts it or not.",
            ToolSchema.Object(
                ("style", ToolSchema.OrNull(ToolSchema.Choice<AccompanimentStyle>()), "The pattern, or null to keep that of the variant built from, an accompaniment, and change only its chords."),
                ("chords", ToolSchema.OrNull(ToolSchema.List(
                    ToolSchema.Object(
                        ("bar", ToolSchema.Integer(0, AssistantTools.MaxBarNumber), "The bar of the place, from 1; 0 for a pickup."),
                        ("root", ToolSchema.OrNull(ToolSchema.Choice([.. KeyReference.Roots.Select(static root => root.Letter)])), "The root, or null for silence in the bar."),
                        ("quality", ToolSchema.Choice<ChordQuality>(), "The kind of chord; major for silence.")),
                    1,
                    AssistantTools.MaxEdits)), "Chords the musician asked to have other than they are, or null.")),
            static (piece, parameters) => DraftTools.InDraft(piece, scope => Accompany(scope, parameters)));
        yield return new AssistantTool(
            "place.change",
            ToolKind.ProposeDraft,
            "Proposes a new try of the place: what is written, or the variant built from, with the changes given, which music-core makes; null leaves a thing as it is. The musician hears it and puts it or not.",
            ToolSchema.Object(
                ("from", ToolSchema.Choice("written", "variant"), "What is changed: the place as written, or the variant built from."),
                ("pattern", ToolSchema.OrNull(ToolSchema.Choice<TryPattern>()), "simpler; leftChords: the left hand's notes of a bar as one chord; bassOctaves; bassSingle."),
                ("rhythm", ToolSchema.OrNull(ToolSchema.Choice([.. Enum.GetValues<TryRhythm>().Where(static rhythm => rhythm != TryRhythm.OtherMeter).Select(JsonWrite.Name)])), "earlier and later: by an eighth; straight: dotted and swung pairs even; longer and shorter: twice."),
                ("meter", ToolSchema.OrNull(ToolSchema.Choice(s_meters)), "The same notes with the bar lines of another meter, in place of a rhythm."),
                ("rhythmOnly", ToolSchema.OrNull(ToolSchema.Boolean), "Each hand on one pitch."),
                ("ornaments", ToolSchema.OrNull(ToolSchema.Boolean), "false leaves the grace notes and trills out."),
                ("octave", ToolSchema.OrNull(ToolSchema.Integer(-TryRecipe.MaxOctaves, TryRecipe.MaxOctaves)), "Octaves up."),
                ("semitones", ToolSchema.OrNull(ToolSchema.Integer(-TryRecipe.MaxSemitones, TryRecipe.MaxSemitones)), "Semitones up.")),
            static (piece, parameters) => DraftTools.InDraft(piece, scope => Change(scope, parameters)));
    }

    private static ToolResult Accompany(DraftScope scope, JsonElement parameters)
    {
        Words w = scope.Words;
        AccompanimentStyle? style = Given(parameters, "style") is { } named ? ToolSchema.Read<AccompanimentStyle>(named) : null;
        if (style is null && (scope.Variant is not { } built || TryRecipe.Of(built)?.Accompaniment is null))
        {
            return ToolResult.Refused(w.T("The variant built from is no accompaniment: name a pattern.", "Вариант, из которого собирают, не сопровождение: назовите рисунок."));
        }

        var change = new TryChange
        {
            Style = style,
            Chords = Given(parameters, "chords") is { } chords ? [.. chords.EnumerateArray().Select(chord => (chord.GetProperty("bar").GetInt32() - scope.Base.FirstBar, ChordOf(chord)))] : [],
        };
        return Proposed(scope, "place.accompaniment", style is null ? scope.Variant!.Id : scope.Place.Base, change);
    }

    private static AccompanimentChord ChordOf(JsonElement chord) => Given(chord, "root") is { } root
        ? new AccompanimentChord(KeyReference.Roots.First(each => each.Letter == root.GetString()), ToolSchema.Read<ChordQuality>(chord.GetProperty("quality")))
        : AccompanimentChord.Silence;

    private static ToolResult Change(DraftScope scope, JsonElement parameters)
    {
        Words w = scope.Words;
        TimeSignature? meter = Given(parameters, "meter")?.GetString()!.Split('/') is [var beats, var unit] ? new TimeSignature(int.Parse(beats, System.Globalization.CultureInfo.InvariantCulture), int.Parse(unit, System.Globalization.CultureInfo.InvariantCulture)) : null;
        TryRhythm? rhythm = Given(parameters, "rhythm") is { } named ? TryRecipe.Named<TryRhythm>(named) : null;
        if (meter is not null && rhythm is not null)
        {
            return ToolResult.Refused(w.T("Another meter is a rhythm of its own: name one of the two.", "Другой размер — сам по себе ритм: назовите что-то одно."));
        }

        var change = new TryChange
        {
            Pattern = Given(parameters, "pattern") is { } pattern ? ToolSchema.Read<TryPattern>(pattern) : null,
            Rhythm = meter is null ? rhythm : TryRhythm.OtherMeter,
            Meter = meter,
            RhythmOnly = Given(parameters, "rhythmOnly")?.GetBoolean(),
            Ornaments = Given(parameters, "ornaments")?.GetBoolean(),
            Octave = Given(parameters, "octave")?.GetInt32(),
            Semitones = Given(parameters, "semitones")?.GetInt32(),
        };
        return parameters.GetProperty("from").GetString() == "written" ? Proposed(scope, "place.change", scope.Place.Base, change)
            : scope.Variant is { } variant ? Proposed(scope, "place.change", variant.Id, change)
            : ToolResult.Refused(w.T("The place has nothing but what is written.", "В месте нет ничего, кроме написанного."));
    }

    /// <summary>The new try, or why these notes cannot take it (<see cref="AssistantTools.Call"/> tells the exception's message).</summary>
    private static ToolResult Proposed(DraftScope scope, string tool, string row, TryChange change)
    {
        Words w = scope.Words;
        SourceMusic written = scope.Place.BaseVariant.Music;
        (Draft after, string id) = DraftTries.Copied(
            scope.Draft, scope.Place.Id, row, recipe => change.On(recipe, scope.Place.Base, KeyOf(written), scope.Chords) with { Assistant = true }, scope.At, scope.Ids, w);
        DraftVariant made = after.FindPlace(scope.Place.Id)!.Find(id)!;
        TryRecipe recipe = TryRecipe.Of(made)!;
        if (DraftTries.Same(scope.Place.Find(row)!.Music, made.Music))
        {
            return ToolResult.Refused(w.T("That changes nothing here.", "Здесь это ничего не меняет."));
        }

        string changes = TryLabels.Changes(recipe, made.Music, w);
        string title = recipe.Accompaniment is { } built ? TryLabels.Style(built.Style, w) : Capital(changes);
        return ToolResult.Proposing(new DraftProposal(tool, scope.Place.Id, scope.Draft, after, title, Explained(recipe, made.Music, scope.Place.BaseVariant, changes, w)) { Structure = true, Try = (row, change) });
    }

    /// <summary>What is changed, the chords it stands on and the bars that stay silent, and that a try of other bars will not stand in the piece.</summary>
    private static string Explained(TryRecipe recipe, SourceMusic music, DraftVariant place, string changes, Words w)
    {
        SourceMusic written = place.Music;
        // The numbers the musician sees over the place.
        int first = place.From.Bars?.First ?? written.NumberOf(0);
        List<string> said = [Capital(changes) + "."];
        if (recipe.Accompaniment is { } built)
        {
            MusicalKey key = KeyOf(music);
            said.Add(w.T("Chords: ", "Аккорды: ") + string.Join(", ", built.Chords.Where(static chord => chord.Root is not null).Select(chord => chord.Moved(recipe.Semitones, key).Symbol)) + ".");
            AddBars(said, first, built, static chord => chord is { Root: null, Unnamed: false }, (word, bars) => w.T($"No chord, so silence: {word} {bars}.", $"Аккорда нет, там тишина: {word} {bars}."), w);
            AddBars(said, first, built, static chord => chord.Unnamed, (word, bars) => w.T($"A chord the app cannot name, so silence: {word} {bars}.", $"Аккорд без имени, там тишина: {word} {bars}."), w);
        }

        if (TryFit.Reason(written, music, w) is { } reason)
        {
            said.Add(reason);
        }

        return string.Join(" ", said);
    }

    private static void AddBars(List<string> said, int first, TryAccompaniment built, Func<AccompanimentChord, bool> which, Func<string, string, string> say, Words w)
    {
        int[] bars = [.. built.Chords.Index().Where(each => which(each.Item)).Select(each => first + each.Index)];
        if (bars.Length > 0)
        {
            said.Add(say(bars.Length == 1 ? w.T("bar", "такт") : w.T("bars", "такты"), string.Join(", ", bars)));
        }
    }

    private static string Capital(string text) => text.Length == 0 ? text : char.ToUpperInvariant(text[0]) + text[1..];

    private static MusicalKey KeyOf(SourceMusic music) => TryMusic.KeyOf(music) ?? new MusicalKey(0, Events.KeyMode.Major);

    private static JsonElement? Given(JsonElement parameters, string name) => parameters.GetProperty(name) is { ValueKind: not JsonValueKind.Null } value ? value : null;
}