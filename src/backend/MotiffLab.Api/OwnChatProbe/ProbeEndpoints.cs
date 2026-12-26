using ModelContextProtocol.AspNetCore;

namespace MotiffLab.Api.OwnChatProbe;

/// <summary>
/// The probe of «Свой чат» (brief 4.17; asked for by Andrei on 2026-12-26, before the feature's code): an MCP server with one
/// invented piece and the card CH-33, to see on a phone whether the musician's own chat shows the card and whether it can save
/// without them. It holds nothing of any player, so it asks no sign-in but the word in its address (<see cref="ProbeWord"/>), and is on develop's API only, as «Очистить всё» is
/// (<see cref="TestReset.IsEnabled"/>). It is deleted once the two checks are done.
/// </summary>
internal static class ProbeEndpoints
{
    private const string Path = $"/own-chat-probe/{{word:{ProbeWord.Name}}}";

    public static void AddOwnChatProbe(this IServiceCollection services)
    {
        services.Configure<RouteOptions>(static options => options.SetParameterPolicy<ProbeWord>(ProbeWord.Name));
        services.AddSingleton<ProbeNotes>();
        services.AddSingleton<ProbeLog>();
        services.AddMcpServer(static options => options.ServerInfo = new() { Name = "motiff-lab-probe", Title = "Motiff Lab (проба)", Version = "1" })
            .WithHttpTransport(static options => options.SessionMode = HttpServerSessionMode.Stateless)
            .WithTools<ProbeTools>()
            .WithResources<ProbeCard>();
    }

    public static void MapOwnChatProbe(this IEndpointRouteBuilder app)
    {
        if (!TestReset.IsEnabled(app.ServiceProvider.GetRequiredService<IConfiguration>()))
        {
            return;
        }

        app.MapMcp(Path);
        // What the checks showed, read from outside: which calls came and what became of them, never a note's words.
        app.MapGet($"{Path}/log", static (ProbeLog log) => Results.Ok(log.Read()));
    }
}