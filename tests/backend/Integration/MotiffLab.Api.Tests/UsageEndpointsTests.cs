using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;

using Microsoft.Extensions.DependencyInjection;

using MotiffLab.MusicCore.Accounts;

namespace MotiffLab.Api.Tests;

/// <summary>What the scan server asks and tells of a player's month with the player's token (0053, section 2).</summary>
public sealed class UsageEndpointsTests(ProjectApiTests.Api api) : IClassFixture<ProjectApiTests.Api>
{
    [Fact]
    public async Task What_was_read_is_counted_once_and_may_be_had_again_when_nothing_is_left()
    {
        HttpClient scan = Client(ProjectApiTests.Player());
        Assert.Equal((100, false), Of(await JsonAsync(await scan.GetAsync("/usage/pages"))));
        Assert.Equal((76, true), Of(await JsonAsync(await TakeAsync(scan, "pages", 24, "job-1"))));
        Assert.Equal((76, true), Of(await JsonAsync(await TakeAsync(scan, "pages", 24, "job-1"))));
        // It is read by now, so it counts even beyond what is left.
        JsonElement last = await JsonAsync(await TakeAsync(scan, "pages", 80, "job-2"));
        Assert.Equal((0, true), Of(last));
        Assert.True(last.GetProperty("renews").GetDateTimeOffset() > DateTimeOffset.UtcNow.AddDays(27));

        Assert.Equal((0, true), Of(await JsonAsync(await scan.GetAsync("/usage/pages?receipt=job-1"))));
        Assert.Equal((0, false), Of(await JsonAsync(await scan.GetAsync("/usage/pages?receipt=job-3"))));
        Assert.Equal((3600, false), Of(await JsonAsync(await scan.GetAsync("/usage/recordingSeconds"))));
    }

    [Fact]
    public async Task Only_the_scan_servers_token_of_a_Pro_player_counts()
    {
        Assert.Equal(HttpStatusCode.Unauthorized, (await api.CreateClient().GetAsync("/usage/pages")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await Client(ProjectApiTests.Player(), scope: "Projects.ReadWrite").GetAsync("/usage/pages")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await Client(ProjectApiTests.Player()).GetAsync("/projects")).StatusCode);

        HttpResponseMessage free = await Client(ProjectApiTests.Player(), roles: []).GetAsync("/usage/pages");
        Assert.Equal(HttpStatusCode.Forbidden, free.StatusCode);
        Assert.Equal("pro", (await JsonAsync(free)).GetProperty("code").GetString());
    }

    [Theory]
    [InlineData("strongAnswers", 1, "a", HttpStatusCode.NotFound)]
    [InlineData("pages", 0, "a", HttpStatusCode.BadRequest)]
    [InlineData("pages", -5, "a", HttpStatusCode.BadRequest)]
    [InlineData("pages", 1, null, HttpStatusCode.BadRequest)]
    [InlineData("pages", 1, "a b", HttpStatusCode.BadRequest)]
    public async Task What_makes_no_sense_is_refused_and_not_counted(string counter, int amount, string? receipt, HttpStatusCode status)
    {
        HttpClient scan = Client(ProjectApiTests.Player());
        Assert.Equal(status, (await TakeAsync(scan, counter, amount, receipt)).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await scan.PostAsync("/usage/pages", new StringContent("no json"))).StatusCode);
        Assert.Equal((100, false), Of(await JsonAsync(await scan.GetAsync("/usage/pages"))));
    }

    [Fact]
    public async Task A_counter_that_does_not_answer_is_said_so()
    {
        await using var down = new ProjectApiTests.Api();
        ((InMemoryUsageStore)down.Services.GetRequiredService<IUsageStore>()).Reading = static () => throw new HttpRequestException("Refused");
        HttpResponseMessage silent = await Client(ProjectApiTests.Player(), from: down).GetAsync("/usage/pages");
        Assert.Equal(HttpStatusCode.ServiceUnavailable, silent.StatusCode);
        // Not "unavailable", as when the plan is unknown: the scan server reads for who has Pro.
        Assert.Contains("\"code\":\"usage\"", await silent.Content.ReadAsStringAsync(), StringComparison.Ordinal);
    }

    private static (int Left, bool Counted) Of(JsonElement answer) => (answer.GetProperty("left").GetInt32(), answer.GetProperty("counted").GetBoolean());

    private static async Task<JsonElement> JsonAsync(HttpResponseMessage response) => JsonDocument.Parse(await response.Content.ReadAsStringAsync()).RootElement;

    private static Task<HttpResponseMessage> TakeAsync(HttpClient client, string counter, int amount, string? receipt) =>
        client.PostAsJsonAsync($"/usage/{counter}", new { amount, receipt });

    private HttpClient Client(string player, string scope = "Scan", string[]? roles = null, ProjectApiTests.Api? from = null)
    {
        HttpClient client = (from ?? api).CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", ProjectApiTests.Api.Token(player, scope, roles ?? [Plans.ProRole]));
        return client;
    }
}