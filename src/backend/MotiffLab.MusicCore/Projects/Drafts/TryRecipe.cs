using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Events;
using MotiffLab.MusicCore.Pieces;
using MotiffLab.MusicCore.Projects.File;
using MotiffLab.MusicCore.Time;

namespace MotiffLab.MusicCore.Projects.Drafts;

/// <summary>«Рисунок» of a try, one at a time (instruction of 29 December, part 3, «Изменить пробу»).</summary>
public enum TryPattern
{
    AsWritten,

    /// <summary>«Упростить».</summary>
    Simpler,

    /// <summary>«Левая рука аккордами».</summary>
    LeftChords,

    /// <summary>«Бас октавами».</summary>
    BassOctaves,

    /// <summary>«Бас одной нотой».</summary>
    BassSingle,
}

/// <summary>«Ритм» of a try, one at a time (canvas B-46).</summary>
public enum TryRhythm
{
    AsWritten,

    /// <summary>«Вступить раньше», an eighth.</summary>
    Earlier,

    /// <summary>«Вступить позже», an eighth.</summary>
    Later,

    /// <summary>«Пунктир».</summary>
    Dotted,

    /// <summary>«Свинг».</summary>
    Swing,

    /// <summary>«Ровно»: dotted and swung pairs even again.</summary>
    Straight,

    /// <summary>«Вдвое длиннее».</summary>
    Longer,

    /// <summary>«Вдвое короче».</summary>
    Shorter,

    /// <summary>«Другой размер»: the same notes at the same time, other bar lines (<see cref="TryRecipe.Meter"/>).</summary>
    OtherMeter,
}

/// <summary>
/// How a try of a draft was made, so that its changes add to one another and each can be taken back: the row it starts from
/// and what was changed, one value a kind. The try's notes are worked out from them in one fixed order
/// (<see cref="TryMusic"/>), whatever order the musician chose them in. Kept in the variant's provenance beside its whole
/// music (docs/project-file.md, "Drafts"): the file opens and plays without reading it.
/// </summary>
/// <param name="From">The variant it starts from, or <see cref="Result"/>.</param>
public sealed record TryRecipe(string From)
{
    /// <summary>The param of the provenance that holds a recipe.</summary>
    public const string Param = "try";

    /// <summary>In place of a variant's id: the place as the steps of an older draft's journal left it.</summary>
    public const string Result = "result";

    /// <summary>In place of a variant's id: a try only shown, to be heard before it is put (<see cref="DraftTries.Offered"/>).</summary>
    public const string Offer = "offer";

    public const int MaxOctaves = 3;

    public const int MaxSemitones = 12;

    /// <summary>The try's name as the musician wrote it; null while it goes by its number.</summary>
    public string? Name { get; init => field = PieceMetadata.Clean(value); }

    /// <summary>The accompaniment the try is built as in place of the row it starts from; null for that row's own notes.</summary>
    internal TryAccompaniment? Accompaniment { get; init; }

    /// <summary>The musician put the try because the assistant offered it; a mark of its row alone, the notes are the app's.</summary>
    public bool Assistant { get; init; }

    public TryPattern Pattern { get; init; }

    /// <summary>
    /// Whether a pattern of the bass reads broken chords (<see cref="TryBass"/>), as one chosen since build 1.39 does. A try of build
    /// 1.37 or 1.38 has it false and keeps the notes it had, so what the musician changed by hand in them still finds its notes.
    /// </summary>
    public bool Figures { get; init; }

    public TryRhythm Rhythm { get; init; }

    /// <summary>The time signature of <see cref="TryRhythm.OtherMeter"/>; null with any other rhythm.</summary>
    public TimeSignature? Meter { get; init; }

    /// <summary>«Только ритм»: each hand on one pitch, whatever the rhythm.</summary>
    public bool RhythmOnly { get; init; }

    /// <summary>«Украшения»: false leaves the grace notes and trills out.</summary>
    public bool Ornaments { get; init; } = true;

    public int Octave { get; init => field = value is >= -MaxOctaves and <= MaxOctaves ? value : throw new ArgumentOutOfRangeException(nameof(Octave), value, $"A try moves by {MaxOctaves} octaves at most."); }

    public int Semitones { get; init => field = value is >= -MaxSemitones and <= MaxSemitones ? value : throw new ArgumentOutOfRangeException(nameof(Semitones), value, $"A try moves by {MaxSemitones} semitones at most."); }

    /// <summary>
    /// «Править ноты руками» (build 1.37): the notes changed, added and taken out one by one, laid over the pattern and the
    /// rhythm; what comes after them, «Только ритм», the octave and the key, takes the notes as changed (<see cref="TryNotes"/>).
    /// </summary>
    public NoteEditLog Edits { get; init; } = NoteEditLog.Empty;

    /// <summary>How far the octaves and the semitones together move the notes.</summary>
    internal int MovedBy => (12 * Octave) + Semitones;

    /// <summary>The recipe with <paramref name="pattern"/> chosen; the one it has already stays as it was read.</summary>
    internal TryRecipe In(TryPattern pattern) => pattern == Pattern ? this : this with { Pattern = pattern, Figures = pattern is TryPattern.BassOctaves or TryPattern.BassSingle };

    /// <summary>Whether <paramref name="variant"/> is a try, made by this build or a later one.</summary>
    public static bool IsTry(DraftVariant variant)
    {
        ArgumentNullException.ThrowIfNull(variant);
        return variant.Param(Param) is not null;
    }

    /// <summary>The recipe of <paramref name="variant"/>; null for one that is not a try, or whose recipe holds a kind of change this build does not know, which it shows and never changes.</summary>
    public static TryRecipe? Of(DraftVariant variant)
    {
        ArgumentNullException.ThrowIfNull(variant);
        return variant.Param(Param) is { ValueKind: JsonValueKind.Object } made ? Read(made) : null;
    }

    /// <summary>The provenance of a try made with this recipe.</summary>
    internal NotesProvenance Provenance(DateTimeOffset at) => new(NotesProvenance.Variation) { ParamsJson = Json(), At = at };

    private string Json()
    {
        using var stream = new MemoryStream();
        using (var json = new Utf8JsonWriter(stream))
        {
            json.WriteStartObject();
            json.WriteStartObject(Param);
            json.WriteString("from", From);
            if (Name is not null)
            {
                json.WriteString("name", Name);
            }

            Write(json);
            if (Figures)
            {
                json.WriteBoolean("figures", true);
            }

            if (!Edits.IsEmpty)
            {
                EditsCodec.WriteEdits(json, Edits);
            }

            json.WriteEndObject();
            json.WriteEndObject();
        }

        return Encoding.UTF8.GetString(stream.ToArray());
    }

    /// <summary>What is changed, as the file and the facade's answers name it; what is as written is left out, and the notes changed by hand are no change of drafts.try.</summary>
    internal void Write(Utf8JsonWriter json)
    {
        Accompaniment?.Write(json, "accompaniment");
        if (Assistant)
        {
            json.WriteBoolean("assistant", true);
        }

        if (Pattern != TryPattern.AsWritten)
        {
            json.WriteString("pattern", JsonWrite.Name(Pattern));
        }

        if (Rhythm != TryRhythm.AsWritten)
        {
            json.WriteString("rhythm", JsonWrite.Name(Rhythm));
        }

        if (Meter is { } meter)
        {
            JsonWrite.Numbers(json, "meter", [meter.Numerator, meter.Denominator]);
        }

        if (RhythmOnly)
        {
            json.WriteBoolean("rhythmOnly", true);
        }

        if (!Ornaments)
        {
            json.WriteBoolean("ornaments", false);
        }

        if (Octave != 0)
        {
            json.WriteNumber("octave", Octave);
        }

        if (Semitones != 0)
        {
            json.WriteNumber("semitones", Semitones);
        }
    }

    private static TryRecipe? Read(JsonElement made)
    {
        TryRecipe? recipe = made.TryGetProperty("from", out JsonElement from) && from.ValueKind == JsonValueKind.String && from.GetString() is { Length: > 0 } id ? new TryRecipe(id) : null;
        try
        {
            foreach (JsonProperty field in made.EnumerateObject())
            {
                recipe = recipe is null ? null : field.Name switch
                {
                    "from" => recipe,
                    "name" => recipe with { Name = field.Value.GetString() },
                    "accompaniment" => TryAccompaniment.Read(field.Value) is { } built ? recipe with { Accompaniment = built } : null,
                    "assistant" => recipe with { Assistant = field.Value.GetBoolean() },
                    "pattern" => Named<TryPattern>(field.Value) is { } pattern ? recipe with { Pattern = pattern } : null,
                    "figures" => recipe with { Figures = field.Value.GetBoolean() },
                    "rhythm" => Named<TryRhythm>(field.Value) is { } rhythm ? recipe with { Rhythm = rhythm } : null,
                    "meter" => recipe with { Meter = new TimeSignature(field.Value[0].GetInt32(), field.Value[1].GetInt32()) },
                    "rhythmOnly" => recipe with { RhythmOnly = field.Value.GetBoolean() },
                    "ornaments" => recipe with { Ornaments = field.Value.GetBoolean() },
                    "octave" => recipe with { Octave = field.Value.GetInt32() },
                    "semitones" => recipe with { Semitones = field.Value.GetInt32() },
                    "edits" => recipe with { Edits = new NoteEditLog([.. field.Value.EnumerateArray().Select(EditsCodec.ReadEdit)]) },
                    _ => null,
                };
            }
        }
        catch (Exception exception) when (exception is InvalidOperationException or FormatException or ArgumentException or IndexOutOfRangeException or KeyNotFoundException or ProjectFileException)
        {
            return null;
        }

        return recipe is null || (recipe.Rhythm == TryRhythm.OtherMeter) == (recipe.Meter is not null) ? recipe : null;
    }

    internal static T? Named<T>(JsonElement value)
        where T : struct, Enum => Enum.GetValues<T>().Cast<T?>().FirstOrDefault(each => JsonWrite.Name(each!.Value) == value.GetString());
}