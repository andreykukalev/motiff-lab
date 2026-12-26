using System.Security.Cryptography;

namespace MotiffLab.Api.OwnChatProbe;

/// <summary>A note of the probe: <c>State</c> is one of <see cref="ProbeNotes"/>'s.</summary>
internal sealed record ProbeNote(string Code, string Place, string Text, string State);

/// <summary>
/// The notes the chat suggested, in memory. The chat only suggests; a note is saved by its one-time code, which goes to the
/// card alone (Andrei's assignment of 2026-12-26, second edition, section 3): one code saves one note, a repeat changes nothing, and a note suggested anew replaces
/// the one that waits, whose code then saves nothing.
/// </summary>
internal sealed class ProbeNotes
{
    public const string Waiting = "waiting";
    public const string Saved = "saved";
    public const string Dismissed = "dismissed";
    public const string Replaced = "replaced";
    public const string Unknown = "unknown";

    private const int Most = 50;

    private readonly Lock _lock = new();
    private readonly List<ProbeNote> _notes = [];

    public ProbeNote Suggest(string place, string text)
    {
        lock (_lock)
        {
            if (_notes.FindIndex(static note => note.State == Waiting) is >= 0 and int waiting)
            {
                _notes[waiting] = _notes[waiting] with { State = Replaced };
            }

            if (_notes.Count == Most)
            {
                _notes.RemoveAt(0);
            }

            var note = new ProbeNote(Convert.ToHexStringLower(RandomNumberGenerator.GetBytes(16)), place, text, Waiting);
            _notes.Add(note);
            return note;
        }
    }

    /// <summary>What has become of the note with this code.</summary>
    public string StateOf(string code)
    {
        lock (_lock)
        {
            return _notes.Find(note => note.Code == code)?.State ?? Unknown;
        }
    }

    /// <summary>The musician's answer on the card, <see cref="Saved"/> or <see cref="Dismissed"/>, where the note still waits for one; what stands after it.</summary>
    public string Answer(string code, string answer)
    {
        lock (_lock)
        {
            int index = _notes.FindIndex(note => note.Code == code);
            if (index < 0)
            {
                return Unknown;
            }

            if (_notes[index].State == Waiting)
            {
                _notes[index] = _notes[index] with { State = answer };
            }

            return _notes[index].State;
        }
    }

    /// <summary>The notes in the piece.</summary>
    public ProbeNote[] InPiece()
    {
        lock (_lock)
        {
            return [.. _notes.Where(static note => note.State == Saved)];
        }
    }

    /// <summary>Whether the chat's words hold a code it must never have seen.</summary>
    public bool HoldsCode(string words)
    {
        lock (_lock)
        {
            return _notes.Exists(note => words.Contains(note.Code, StringComparison.OrdinalIgnoreCase));
        }
    }
}