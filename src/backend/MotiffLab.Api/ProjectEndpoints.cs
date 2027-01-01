using System.IO.Compression;
using System.Text.RegularExpressions;

using MotiffLab.Api.Subscriptions;
using MotiffLab.MusicCore.Accounts;
using MotiffLab.MusicCore.Projects;

namespace MotiffLab.Api;

/// <summary>
/// The player's projects: list, read, save and delete one, and delete everything (the right to erasure). A save with
/// <c>If-Match</c> replaces the copy that still has that ETag (<c>If-Match: *</c>: any copy kept); a save without it (a
/// first upload, with or without <c>If-None-Match: *</c>) only creates the project and never writes over one kept with its
/// id (#321, 0026 S4): both answer 412, which the app treats as a copy changed online, fetched and merged, never as a success. A delete with
/// <c>If-Match</c> deletes only the copy that still has that ETag (412 otherwise), so a piece removed on one device does not
/// take away what another saved since.
/// A project travels as its project file (<see cref="ProjectFile"/>), the same bytes the app autosaves and exports. The API
/// checks only its envelope (0026 S2; <see cref="ProjectFile.ReadEnvelope"/>): the format, the version, the id and the
/// size, never the musical content, so it stores a file of a later version than its own exactly as it was sent.
/// Saving is free since version 0.2 (0025, section 8): a free account keeps up to <see cref="Plans.FreeProjectsOnline"/>
/// pieces online, and a new piece beyond them is refused with the code "quota" and stays on the device; the pieces already
/// online keep syncing. Pro has no such limit. Reading, listing and deleting are on every plan.
/// </summary>
internal static partial class ProjectEndpoints
{
    /// <summary>A project file above this size is refused; its source is most of it, and few scores come near.</summary>
    public const int MaxFileBytes = 16 * 1024 * 1024;

    /// <summary>Packed files above this do not fit a Cosmos DB document (2 MB with the summary beside them).</summary>
    public const int MaxPackedChars = 1_900_000;

    public static void MapProjects(this IEndpointRouteBuilder app)
    {
        RouteGroupBuilder projects = app.MapGroup("/projects").RequireAuthorization(Player.Policy);
        bool resets = TestReset.IsEnabled(app.ServiceProvider.GetRequiredService<IConfiguration>());

        // In the develop deployment the list also says the player's last reset (TestReset), in a header, so the shape stays.
        projects.MapGet("/", async (HttpContext http, IProjectStore store, CancellationToken cancel) =>
        {
            await TestReset.AddStampAsync(http, store, resets, cancel);
            return Results.Ok(await store.ListAsync(Player.Id(http.User), cancel));
        });

        projects.MapGet("/{id}", async (string id, HttpContext http, IProjectStore store, CancellationToken cancel) =>
        {
            if (!IsProjectId(id) || await store.GetAsync(Player.Id(http.User), id, cancel) is not { } stored)
            {
                return Problem(StatusCodes.Status404NotFound, "There is no such project.");
            }

            http.Response.Headers.ETag = stored.ETag;
            return Results.Bytes(Unpack(stored.PackedFile), "application/json");
        });

        projects.MapPut("/{id}", (string id, HttpContext http, IProjectStore store, PlanBook plans, CancellationToken cancel) =>
            SaveAsync(id, http, store, plans, resets, cancel));

        projects.MapDelete("/{id}", async (string id, HttpContext http, IProjectStore store, CancellationToken cancel) =>
        {
            try
            {
                return IsProjectId(id) && await store.DeleteAsync(Player.Id(http.User), id, await IfMatchAsync(http.Request, async () => (await store.GetAsync(Player.Id(http.User), id, cancel))?.ETag), cancel)
                    ? Results.NoContent()
                    : Problem(StatusCodes.Status404NotFound, "There is no such project.");
            }
            catch (ConflictException error)
            {
                return Problem(StatusCodes.Status412PreconditionFailed, error.Message);
            }
        });

        // Everything the player keeps here goes; the account itself is the tenant's, deleted there.
        app.MapDelete("/me", async (HttpContext http, IProjectStore store, CancellationToken cancel) =>
            Results.Ok(new { deletedProjects = await store.DeleteAllAsync(Player.Id(http.User), cancel) }))
            .RequireAuthorization(Player.Policy);
        app.MapTestReset();
        // The library's files sit beside the projects, synced by the same rules.
        app.MapLibraryFile(LibraryFileKind.Playlists);
        app.MapLibraryFile(LibraryFileKind.Stack);
    }

    /// <summary>Saves the project sent: over the stored one when <c>If-Match</c> still names it, else only as a new one.</summary>
    private static async Task<IResult> SaveAsync(string id, HttpContext http, IProjectStore store, PlanBook plans, bool resets, CancellationToken cancel)
    {
        if (!IsProjectId(id))
        {
            return Problem(StatusCodes.Status400BadRequest, "A project id has letters, digits, - and _ only.");
        }

        if (await TestReset.IsStaleAsync(http, store, resets, cancel))
        {
            return Problem(StatusCodes.Status409Conflict, "Everything was cleared for a new testing cycle since this device last looked; it clears its own library first.", "reset");
        }

        if (await IsBeyondPlanAsync(http, store, plans, id, cancel))
        {
            return Problem(StatusCodes.Status403Forbidden, $"A free account keeps {Plans.FreeProjectsOnline} pieces online; this one stays on the device.", "quota");
        }

        byte[]? file = await ReadBodyAsync(http.Request, MaxFileBytes, cancel);
        if (file is null)
        {
            return Problem(StatusCodes.Status413PayloadTooLarge, $"The project is larger than {MaxFileBytes / (1024 * 1024)} MB.");
        }

        ProjectEnvelope project;
        try
        {
            project = ProjectFile.ReadEnvelope(file);
        }
        catch (ProjectFileException error)
        {
            return Problem(StatusCodes.Status400BadRequest, error.Message);
        }

        if (project.Id != id)
        {
            return Problem(StatusCodes.Status400BadRequest, "The project file belongs to another project.");
        }

        string packed = Pack(file);
        if (packed.Length > MaxPackedChars)
        {
            return Problem(StatusCodes.Status413PayloadTooLarge, "The project is too large to save online yet; it stays on this device.");
        }

        try
        {
            string etag = await store.PutAsync(Player.Id(http.User), project.Summary, packed, await IfMatchAsync(http.Request, async () => (await store.GetAsync(Player.Id(http.User), id, cancel))?.ETag), cancel);
            http.Response.Headers.ETag = etag;
            return Results.NoContent();
        }
        catch (ConflictException error)
        {
            return Problem(StatusCodes.Status412PreconditionFailed, error.Message);
        }
    }

    /// <summary>An ETag no stored copy has, for <c>If-Match: *</c> when none is kept.</summary>
    private const string NoCopy = "\"none\"";

    /// <summary>
    /// The ETag a request's <c>If-Match</c> names, or null without one. <c>If-Match: *</c> names any copy kept (RFC 9110,
    /// 13.1.1): the stored one's ETag (<paramref name="kept"/>, null with none kept), or, with none kept, one no copy has,
    /// so a save answers 412 and a delete 404.
    /// </summary>
    internal static async Task<string?> IfMatchAsync(HttpRequest request, Func<Task<string?>> kept)
    {
        if (request.Headers.IfMatch.Count == 0)
        {
            return null;
        }

        string named = request.Headers.IfMatch.ToString();
        return named.Trim() != "*" ? named : await kept() ?? NoCopy;
    }

    /// <summary>True when the project is new online and the player already keeps <see cref="Plans.FreeProjectsOnline"/> pieces there.</summary>
    private static async Task<bool> IsBeyondPlanAsync(HttpContext http, IProjectStore store, PlanBook plans, string id, CancellationToken cancel)
    {
        if (Player.Plan(http).Plan == Plan.Pro)
        {
            return false;
        }

        // The subscription is asked last, as few come this far.
        IReadOnlyList<StoredSummary> kept = await store.ListAsync(Player.Id(http.User), cancel);
        return kept.Count >= Plans.FreeProjectsOnline && !kept.Any(summary => summary.Id == id) && (await plans.OfAsync(http, cancel)).Plan != Plan.Pro;
    }

    /// <summary>The project file, gzipped and in base64, so a typical score fits one document.</summary>
    internal static string Pack(byte[] file)
    {
        using var buffer = new MemoryStream();
        using (var gzip = new GZipStream(buffer, CompressionLevel.SmallestSize, leaveOpen: true))
        {
            gzip.Write(file);
        }

        return Convert.ToBase64String(buffer.GetBuffer(), 0, (int)buffer.Length);
    }

    internal static byte[] Unpack(string packed)
    {
        using var gzip = new GZipStream(new MemoryStream(Convert.FromBase64String(packed)), CompressionMode.Decompress);
        using var file = new MemoryStream();
        gzip.CopyTo(file);
        return file.ToArray();
    }

    // Project ids are made by the app (p_…); anything else could not be a Cosmos DB id.
    internal static bool IsProjectId(string id) => ProjectId().IsMatch(id);

    [GeneratedRegex("^[A-Za-z0-9_-]{1,64}$", RegexOptions.CultureInvariant)]
    private static partial Regex ProjectId();

    /// <summary>The body, or null when it is larger than <paramref name="most"/> bytes.</summary>
    internal static async Task<byte[]?> ReadBodyAsync(HttpRequest request, int most, CancellationToken cancel)
    {
        if (request.ContentLength > most)
        {
            return null;
        }

        using var body = new MemoryStream();
        byte[] chunk = new byte[81920];
        int read;
        while ((read = await request.Body.ReadAsync(chunk, cancel)) > 0)
        {
            if (body.Length + read > most)
            {
                return null;
            }

            body.Write(chunk, 0, read);
        }

        return body.ToArray();
    }

    internal static IResult Problem(int status, string message, string? code = null) =>
        code is null
            ? Results.Json(new { message }, statusCode: status, contentType: "application/json")
            : Results.Json(new { message, code }, statusCode: status, contentType: "application/json");
}