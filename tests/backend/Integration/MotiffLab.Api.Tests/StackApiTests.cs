using System.Net;
using System.Net.Http.Headers;
using System.Text;

namespace MotiffLab.Api.Tests;

/// <summary>The musician's stack of pieces online (0054): kept by the rules of the playlists (<see cref="PlaylistsApiTests"/>), in a document of its own.</summary>
public sealed class StackApiTests(ProjectApiTests.Api api) : IClassFixture<ProjectApiTests.Api>
{
    [Fact]
    public async Task The_stack_is_kept_as_sent_beside_the_playlists_and_saved_only_over_the_copy_last_seen()
    {
        HttpClient client = Client();
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync("/stack")).StatusCode);

        HttpResponseMessage first = await client.PutAsync("/stack", ProjectApiTests.Json(Stack("p_a")));
        Assert.Equal(HttpStatusCode.NoContent, first.StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync("/playlists")).StatusCode);

        Assert.Equal(HttpStatusCode.NoContent, (await SaveAsync(client, Stack("p_b"), first.Headers.ETag!)).StatusCode);
        Assert.Equal(HttpStatusCode.PreconditionFailed, (await SaveAsync(client, Stack("p_c"), first.Headers.ETag!)).StatusCode);
        Assert.Equal(HttpStatusCode.PreconditionFailed, (await client.PutAsync("/stack", ProjectApiTests.Json(Stack("p_c")))).StatusCode);

        HttpResponseMessage read = await client.GetAsync("/stack");
        Assert.Equal(Stack("p_b"), await read.Content.ReadAsByteArrayAsync());
        Assert.Equal(HttpStatusCode.NotFound, (await Client().GetAsync("/stack")).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await api.CreateClient().GetAsync("/stack")).StatusCode);
    }

    [Fact]
    public async Task Another_file_is_refused_as_a_stack()
    {
        HttpClient client = Client();
        byte[] playlists = Encoding.UTF8.GetBytes("""{"format":"motiff-lab-playlists","version":1,"minReader":1,"playlists":[]}""");

        Assert.Equal(HttpStatusCode.BadRequest, (await client.PutAsync("/stack", ProjectApiTests.Json(playlists))).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync("/stack")).StatusCode);
    }

    [Fact]
    public async Task Deleting_the_account_data_erases_the_stack()
    {
        HttpClient client = Client();
        await client.PutAsync("/stack", ProjectApiTests.Json(Stack("p_a")));

        await client.DeleteAsync("/me");

        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync("/stack")).StatusCode);
    }

    private static byte[] Stack(string piece) => Encoding.UTF8.GetBytes(
        $$"""{"format":"motiff-lab-stack","version":1,"minReader":1,"pieces":[{"id":"{{piece}}","at":1798884000000}],"removed":[],"arranged":0,"playlist":null,"linked":0}""");

    private static Task<HttpResponseMessage> SaveAsync(HttpClient client, byte[] file, EntityTagHeaderValue etag)
    {
        var request = new HttpRequestMessage(HttpMethod.Put, "/stack") { Content = ProjectApiTests.Json(file) };
        request.Headers.IfMatch.Add(etag);
        return client.SendAsync(request);
    }

    /// <summary>A new player on the free plan.</summary>
    private HttpClient Client()
    {
        HttpClient client = api.CreateClient();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", ProjectApiTests.Api.Token(ProjectApiTests.Player(), "Projects.ReadWrite", []));
        return client;
    }
}