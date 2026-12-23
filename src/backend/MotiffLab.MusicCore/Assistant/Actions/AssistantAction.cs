using System.Text.Json;

namespace MotiffLab.MusicCore.Assistant.Actions;

/// <summary>
/// What an action's call asks the device to do (decision record 0045, section 5): the call checked, its place resolved in
/// the piece and its values in range. music-core does nothing itself: the device carries it out by the tool's name, through
/// the model that owns the state, and says what happened.
/// </summary>
internal sealed record AssistantAction(Action<Utf8JsonWriter> Fields)
{
    /// <summary>An action with nothing to say beside its name.</summary>
    public static AssistantAction Bare { get; } = new(static _ => { });

    /// <summary>"action": {…}, its values and its places in ticks.</summary>
    public void Write(Utf8JsonWriter json)
    {
        json.WriteStartObject("action");
        Fields(json);
        json.WriteEndObject();
    }
}
