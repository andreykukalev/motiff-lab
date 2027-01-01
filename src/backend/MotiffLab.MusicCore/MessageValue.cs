using System.Globalization;

namespace MotiffLab.MusicCore;

/// <summary>A named value a <see cref="Message"/> puts into its text: words, a number, or a yes or no that only chooses between texts.</summary>
internal readonly record struct MessageValue
{
    private readonly string? _text;
    private readonly decimal? _number;

    private MessageValue(string text, decimal? number) => (_text, _number) = (text, number);

    /// <summary>The value as it stands in the text, and as a <c>select</c> compares it: "yes" and "other" for a yes or no.</summary>
    public string Text => _text ?? "";

    /// <summary>The number a <c>plural</c> goes by.</summary>
    public decimal Number => _number ?? throw new FormatException($"“{_text}” is not a number.");

    public static implicit operator MessageValue(string text) => new(text, null);

    public static implicit operator MessageValue(int number) => new(number.ToString(CultureInfo.InvariantCulture), number);

    public static implicit operator MessageValue(decimal number) => new(number.ToString(CultureInfo.InvariantCulture), number);

    public static implicit operator MessageValue(bool yes) => new(yes ? "yes" : "other", null);
}