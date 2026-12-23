using System.Text.Json;

using Microsoft.AspNetCore.Http.Features;
using Microsoft.Net.Http.Headers;

using MotiffLab.MusicCore.Assistant.Answers;
using MotiffLab.MusicCore.Assistant.Conversation;

namespace MotiffLab.Api.Assistant;

/// <summary>
/// Writes a turn's reply to the device (docs/assistant-answer.md, "As it is written"). A device that accepts
/// text/event-stream gets an event for each time more of the answer is ready and a last one that says what stands, each
/// one <see cref="TurnReply"/> as JSON in its data; any other device gets the last reply alone, as JSON.
/// </summary>
internal sealed class TurnResponse(HttpContext http)
{
    private const string EventStream = "text/event-stream";

    private readonly bool _asWritten = http.Request.GetTypedHeaders().Accept.Any(static type => type.MediaType.Equals(EventStream, StringComparison.OrdinalIgnoreCase));

    /// <summary>Sends what is ready of the answer at once; nothing to a device that waits for the whole reply.</summary>
    public Task AnsweringAsync(CheckedAnswer ready, CancellationToken cancel) =>
        _asWritten ? EventAsync(TurnReply.Answering(ready), cancel) : Task.CompletedTask;

    /// <summary>Sends the last reply, after which nothing follows.</summary>
    public async Task EndAsync(TurnReply reply, CancellationToken cancel)
    {
        if (_asWritten)
        {
            await EventAsync(reply, cancel);
            return;
        }

        http.Response.ContentType = "application/json";
        await http.Response.Body.WriteAsync(Json(reply), cancel);
    }

    private async Task EventAsync(TurnReply reply, CancellationToken cancel)
    {
        HttpResponse response = http.Response;
        if (!response.HasStarted)
        {
            http.Features.Get<IHttpResponseBodyFeature>()?.DisableBuffering();
            response.ContentType = EventStream;
            response.Headers[HeaderNames.CacheControl] = "no-cache, no-store";
        }

        // The JSON is one line: the writer escapes every line break of a text.
        await response.Body.WriteAsync("data: "u8.ToArray(), cancel);
        await response.Body.WriteAsync(Json(reply), cancel);
        await response.Body.WriteAsync("\n\n"u8.ToArray(), cancel);
        await response.Body.FlushAsync(cancel);
    }

    private static ReadOnlyMemory<byte> Json(TurnReply reply)
    {
        using var buffer = new MemoryStream();
        using (var json = new Utf8JsonWriter(buffer))
        {
            reply.Write(json);
        }

        return buffer.ToArray();
    }
}
