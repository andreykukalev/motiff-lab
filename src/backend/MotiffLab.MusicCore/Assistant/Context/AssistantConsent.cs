using System.Text.Json;

namespace MotiffLab.MusicCore.Assistant.Context;

/// <summary>
/// One item of the list the musician agrees to before their first question (decision record 0045, section 4; brief
/// 4.14.6), in the list's order. The apps hold its words by its id; music-core holds which item covers what is sent.
/// </summary>
public enum ConsentItem
{
    /// <summary>The piece's title and its composer.</summary>
    Title,

    /// <summary>The notes of the place asked about, with the musician's corrections of them.</summary>
    PlaceNotes,

    /// <summary>The notes of the places the musician named in the question, and of a take in a draft: on the list of 2.0, part of <see cref="AttachedNotes"/> since.</summary>
    QuestionNotes,

    /// <summary>The notes of every place attached to the question or named in it, all the piece's when the whole piece is, and of a take in a draft.</summary>
    AttachedNotes,

    /// <summary>What music-core found in the place and in the whole piece.</summary>
    Facts,

    /// <summary>The key, the meter and the tempo the musician named.</summary>
    Named,

    /// <summary>The musician's work on the piece: phrases and parts with their names, sections, chords they set, labels, bookmarks, fingers.</summary>
    Work,

    /// <summary>The musician's own observations about music.</summary>
    Observations,

    /// <summary>The question and the conversation.</summary>
    Conversation,
}

/// <summary>What the musician agreed to: the list's version and the company named with it.</summary>
public sealed record ConsentGiven(string Version, string? Provider);

/// <summary>
/// The assistant's one consent (decision record 0045, section 4): the version of its list, the items, and the company whose
/// model answers. The apps show it and keep what was agreed to; each turn carries that, and the relay refuses a turn whose
/// consent is not this one, or the one before it while iPads still ask under that (<see cref="Accepts"/>). A change of the
/// list or of the company asks again.
/// </summary>
public static class AssistantConsent
{
    /// <summary>The version of the list as it is now: another one whenever the items change.</summary>
    public const string Version = "2.1";

    /// <summary>
    /// The list the builds up to 1.32 ask consent to: one place's notes, and no whole piece's. The relay is released before the app, so it still
    /// answers a turn under it, which holds only what it covers (<see cref="Lets"/>); a device with this list asks again.
    /// </summary>
    public const string EarlierVersion = "2.0";

    /// <summary>The list a 1.x build asked consent to, named here so the first consent of 2.0 can say what is new since then.</summary>
    public const string FirstVersion = "1";

    /// <summary>
    /// The company whose model answers for the app, named in the consent before the release; null until it is chosen (Andrei's
    /// answers of 2026-12-22). Changing it asks every musician again. A musician who chose a model on a key of their own
    /// agrees to that model's company instead (<see cref="Claude"/>), as "company" below.
    /// </summary>
    public static string? Provider => null;

    /// <summary>The company of Claude, which answers on the musician's own key (0045, section 4, of 2026-12-26).</summary>
    public const string Claude = "Anthropic";

    private static readonly Dictionary<string, ConsentItem[]> s_lists = new(StringComparer.Ordinal)
    {
        [FirstVersion] = [ConsentItem.PlaceNotes, ConsentItem.Facts, ConsentItem.Conversation],
        [EarlierVersion] = [.. Enum.GetValues<ConsentItem>().Where(static item => item != ConsentItem.AttachedNotes)],
        [Version] = [.. Enum.GetValues<ConsentItem>().Where(static item => item != ConsentItem.QuestionNotes)],
    };

    /// <summary>What a question sends, in the list's order.</summary>
    public static IReadOnlyList<ConsentItem> Items => s_lists[Version];

    /// <summary>Whether <paramref name="given"/> is consent to what a question sends now, to <paramref name="company"/>'s model (null: the app's).</summary>
    public static bool Covers(ConsentGiven? given, string? company = null) =>
        given?.Version == Version && Accepts(given, company);

    /// <summary>Whether the relay answers a turn under <paramref name="given"/>: the list of now or <see cref="EarlierVersion"/>, given to <paramref name="company"/>'s model (null: the app's).</summary>
    public static bool Accepts(ConsentGiven? given, string? company = null) =>
        given is { Version: Version or EarlierVersion } && given.Provider == (company ?? Provider);

    /// <summary>Whether the list <paramref name="version"/> lets <paramref name="item"/> go.</summary>
    internal static bool Lets(string version, ConsentItem item) =>
        s_lists.GetValueOrDefault(version) is { } list && (list.Contains(item) || (item == ConsentItem.QuestionNotes && list.Contains(ConsentItem.AttachedNotes)));

    /// <summary>The items that are not on the list <paramref name="given"/> agreed to; none for a first consent, which has nothing to compare with.</summary>
    public static IReadOnlyList<ConsentItem> NewSince(ConsentGiven? given) =>
        given is null ? [] : [.. Items.Except(s_lists.GetValueOrDefault(given.Version) ?? [])];

    /// <summary>"placeNotes".</summary>
    public static string Id(ConsentItem item) => ToolSchema.Camel(item.ToString());

    /// <summary>
    /// {"version", "provider", "state": "given" (it covers a question now), "again" (another list or company was agreed to) or
    /// "first", "items": [{"id", "new"}]}, "new" for an item added since the list agreed to; asked for <paramref name="company"/>'s
    /// model (null: the app's).
    /// </summary>
    public static void Write(Utf8JsonWriter json, ConsentGiven? given, string? company = null)
    {
        ArgumentNullException.ThrowIfNull(json);
        IReadOnlyList<ConsentItem> added = NewSince(given);
        json.WriteString("version", Version);
        json.WriteString("provider", company ?? Provider);
        json.WriteString("state", Covers(given, company) ? "given" : given is null ? "first" : "again");
        json.WriteStartArray("items");
        foreach (ConsentItem item in Items)
        {
            json.WriteStartObject();
            json.WriteString("id", Id(item));
            json.WriteBoolean("new", added.Contains(item));
            json.WriteEndObject();
        }

        json.WriteEndArray();
    }
}