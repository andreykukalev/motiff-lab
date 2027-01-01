using MotiffLab.MusicCore.Projects;
using MotiffLab.MusicCore.Projects.Playlists;
using MotiffLab.MusicCore.Projects.Stacks;

namespace MotiffLab.Api;

/// <summary>
/// A file of the player's library that is theirs alone, one document each, as music-core writes it: the playlists (version
/// 1.7, docs/playlists-file.md) and the stack of pieces (0054, docs/stack-file.md).
/// </summary>
/// <param name="Name">Its address, and its document's kind.</param>
/// <param name="Check">Reads its envelope (the format, the version and the oldest reader); throws <see cref="ProjectFileException"/> for what is no such file.</param>
internal sealed record LibraryFileKind(string Name, Action<byte[]> Check)
{
    public static readonly LibraryFileKind Playlists = new("playlists", static file => PlaylistsEnvelope.Read(file));

    public static readonly LibraryFileKind Stack = new("stack", static file => StackEnvelope.Read(file));
}

/// <summary>
/// The library's files (<see cref="LibraryFileKind"/>), kept beside the player's projects and erased with them
/// (<c>DELETE /me</c>, the test reset). The apps merge them themselves (<c>playlists.resolve</c>, <c>stack.resolve</c>): a
/// save with <c>If-Match</c> replaces only the copy that still has that ETag (<c>If-Match: *</c>: any copy kept), a save
/// without it only creates the document, and both answer 412 otherwise, so the app fetches, merges and sends again, as it
/// does a project. The API checks only the envelope and the size, never what the file holds, so it keeps a file of a later
/// version than its own exactly as it was sent. On every plan: sync between the workspaces is free (0025, section 8), and
/// one document needs no quota of its own.
/// </summary>
internal static class LibraryFileEndpoints
{
    /// <summary>A file above this size is refused: thousands of pieces on dozens of playlists take a few hundred kilobytes, and it packs to far less than a document holds.</summary>
    public const int MaxFileBytes = 1024 * 1024;

    public static void MapLibraryFile(this IEndpointRouteBuilder app, LibraryFileKind kind)
    {
        RouteGroupBuilder files = app.MapGroup($"/{kind.Name}").RequireAuthorization(Player.Policy);
        bool resets = TestReset.IsEnabled(app.ServiceProvider.GetRequiredService<IConfiguration>());

        // The file as sent, its ETag and when it was saved (Last-Modified), for the merge of the playlists.
        files.MapGet("/", async (HttpContext http, IProjectStore store, CancellationToken cancel) =>
        {
            if (await store.GetFileAsync(Player.Id(http.User), kind, cancel) is not { } stored)
            {
                return ProjectEndpoints.Problem(StatusCodes.Status404NotFound, $"There is no {kind.Name} file online yet.");
            }

            http.Response.Headers.ETag = stored.ETag;
            http.Response.GetTypedHeaders().LastModified = stored.SavedAt;
            return Results.Bytes(ProjectEndpoints.Unpack(stored.PackedFile), "application/json");
        });

        files.MapPut("/", (HttpContext http, IProjectStore store, CancellationToken cancel) => SaveAsync(http, store, kind, resets, cancel));
    }

    /// <summary>Keeps the file sent: over the stored one when <c>If-Match</c> still names it, else only as a new one.</summary>
    private static async Task<IResult> SaveAsync(HttpContext http, IProjectStore store, LibraryFileKind kind, bool resets, CancellationToken cancel)
    {
        if (await TestReset.IsStaleAsync(http, store, resets, cancel))
        {
            return ProjectEndpoints.Problem(StatusCodes.Status409Conflict, "Everything was cleared for a new testing cycle since this device last looked; it clears its own library first.", "reset");
        }

        if (await ProjectEndpoints.ReadBodyAsync(http.Request, MaxFileBytes, cancel) is not { } file)
        {
            return ProjectEndpoints.Problem(StatusCodes.Status413PayloadTooLarge, $"The {kind.Name} file is larger than {MaxFileBytes / 1024} KB.");
        }

        try
        {
            kind.Check(file);
        }
        catch (ProjectFileException error)
        {
            return ProjectEndpoints.Problem(StatusCodes.Status400BadRequest, error.Message);
        }

        string owner = Player.Id(http.User);
        try
        {
            string? ifMatch = await ProjectEndpoints.IfMatchAsync(http.Request, async () => (await store.GetFileAsync(owner, kind, cancel))?.ETag);
            http.Response.Headers.ETag = await store.PutFileAsync(owner, kind, ProjectEndpoints.Pack(file), ifMatch, cancel);
            return Results.NoContent();
        }
        catch (ConflictException)
        {
            return ProjectEndpoints.Problem(StatusCodes.Status412PreconditionFailed, $"The {kind.Name} file changed online since this device read it.");
        }
    }
}