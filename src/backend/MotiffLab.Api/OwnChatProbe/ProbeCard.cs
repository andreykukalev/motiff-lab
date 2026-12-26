using System.ComponentModel;

using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace MotiffLab.Api.OwnChatProbe;

/// <summary>The card CH-33 (<c>card.html</c>), as MCP Apps serves an app's page.</summary>
internal sealed class ProbeCard
{
    private static readonly string Page = Read();

    [McpServerResource(UriTemplate = "ui://motiff-lab/note-card.html", Name = "note_card", MimeType = "text/html;profile=mcp-app")]
    [Description("The card that asks the musician whether to save a note.")]
    public static ResourceContents Card() => new TextResourceContents
    {
        Uri = "ui://motiff-lab/note-card.html",
        MimeType = "text/html;profile=mcp-app",
        Text = Page,
        Meta = new() { ["ui"] = new System.Text.Json.Nodes.JsonObject { ["prefersBorder"] = true } },
    };

    private static string Read()
    {
        using Stream stream = typeof(ProbeCard).Assembly.GetManifestResourceStream("own-chat-card.html")!;
        using var reader = new StreamReader(stream);
        return reader.ReadToEnd();
    }
}