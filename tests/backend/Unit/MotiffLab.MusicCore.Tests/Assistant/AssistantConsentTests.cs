using System.Text;
using System.Text.Json;

using MotiffLab.MusicCore.Assistant.Context;

namespace MotiffLab.MusicCore.Tests.Assistant;

/// <summary>
/// The assistant's one consent (decision record 0045, section 4) and what ties it to what is sent, both ways: every part of
/// the context is covered by an item of the list, every item covers something that goes, and the list does not change
/// without a new version.
/// </summary>
public class AssistantConsentTests
{
    /// <summary>
    /// The lists musicians were asked to agree to, by version. A changed list is a new version and a new line here: never
    /// change the items of one that is written.
    /// </summary>
    private static readonly Dictionary<string, string[]> s_asked = new()
    {
        ["2.0"] = ["title", "placeNotes", "questionNotes", "facts", "named", "work", "observations", "conversation"],
        ["2.1"] = ["title", "placeNotes", "attachedNotes", "facts", "named", "work", "observations", "conversation"],
    };

    /// <summary>
    /// Every part that may leave the device, with the item that covers it. A new or changed line changes what a musician
    /// agreed to: check that the words of its item still say it, or the consent needs a new version.
    /// </summary>
    private static readonly string[] s_covered =
    [
        "place.notes: placeNotes", "attached.notes: attachedNotes", "question.notes: questionNotes", "draft.notes: questionNotes", "written: facts", "doubt: facts",
        "place.facts: facts", "piece.facts: facts",
        "named: named", "phrases: work", "sections: work", "chords: work", "labels: work", "bookmarks: work", "fingers: work", "corrections: placeNotes", "observations: observations",
    ];

    [Fact]
    public void The_list_is_the_one_its_version_was_agreed_to()
    {
        Assert.Equal(s_asked[AssistantConsent.Version], AssistantConsent.Items.Select(AssistantConsent.Id));
        Assert.Equal(s_covered, ContextParts.All.Select(part => $"{part.Name}: {AssistantConsent.Id(part.Item)}"));
    }

    [Fact]
    public void Every_part_is_covered_by_an_item_and_every_item_covers_something_that_goes()
    {
        Assert.All(ContextParts.All, part => Assert.True(AssistantConsent.Lets(AssistantConsent.Version, part.Item)));
        Assert.Equal(ContextParts.All.Count, ContextParts.All.Select(part => part.Name).Distinct().Count());

        // The title and composer are the context's header, the question and the conversation the turn's own.
        Assert.Equal(
            AssistantConsent.Items.Order(),
            ContextParts.All.Select(part => part.Item).Where(AssistantConsent.Items.Contains).Append(ConsentItem.Title).Append(ConsentItem.Conversation).Distinct().Order());
    }

    [Fact]
    public void Only_the_version_and_the_company_of_now_cover_a_question()
    {
        Assert.False(AssistantConsent.Covers(null));
        Assert.True(AssistantConsent.Covers(new ConsentGiven(AssistantConsent.Version, AssistantConsent.Provider)));
        Assert.False(AssistantConsent.Covers(new ConsentGiven(AssistantConsent.FirstVersion, AssistantConsent.Provider)));
        Assert.False(AssistantConsent.Covers(new ConsentGiven(AssistantConsent.Version, "Another company")));
    }

    [Fact]
    public void A_consent_to_the_apps_model_does_not_cover_Claude_on_the_musicians_key_nor_the_other_way_round()
    {
        var toTheApps = new ConsentGiven(AssistantConsent.Version, AssistantConsent.Provider);
        var toClaude = new ConsentGiven(AssistantConsent.Version, "Anthropic");
        Assert.True(AssistantConsent.Covers(toClaude, AssistantConsent.Claude));
        Assert.False(AssistantConsent.Covers(toTheApps, AssistantConsent.Claude));
        Assert.False(AssistantConsent.Covers(toClaude));
    }

    [Fact]
    public void The_first_consent_has_nothing_new_and_one_after_1x_names_what_was_added()
    {
        Assert.Equal(("first", ""), Asked(null));
        Assert.Equal(("again", "title attachedNotes named work observations"), Asked(new ConsentGiven(AssistantConsent.FirstVersion, null)));
        Assert.Equal(("again", "attachedNotes"), Asked(new ConsentGiven("2.0", AssistantConsent.Provider)));
        Assert.Equal(("given", ""), Asked(new ConsentGiven(AssistantConsent.Version, AssistantConsent.Provider)));
        Assert.Equal(("again", ""), Asked(new ConsentGiven(AssistantConsent.Version, "Another company")));

        static (string? State, string New) Asked(ConsentGiven? given)
        {
            using var buffer = new MemoryStream();
            using (var json = new Utf8JsonWriter(buffer))
            {
                json.WriteStartObject();
                AssistantConsent.Write(json, given);
                json.WriteEndObject();
            }

            JsonElement written = JsonDocument.Parse(Encoding.UTF8.GetString(buffer.ToArray())).RootElement;
            return (written.GetProperty("state").GetString(), string.Join(' ', written.GetProperty("items").EnumerateArray().Where(static item => item.GetProperty("new").GetBoolean()).Select(static item => item.GetProperty("id").GetString())));
        }
    }
}