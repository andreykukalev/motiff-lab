namespace MotiffLab.Api.OwnChatProbe;

/// <summary>The invented piece the probe talks about: no player's, nobody's music.</summary>
internal static class ProbePiece
{
    public const string Title = "Вечерняя прогулка";
    public const string Whole = "Вся пьеса";

    private static readonly string[] Bars = ["1–4", "5–8", "9–12", "13–16"];

    /// <summary>A phrase by its number, as the card names it; the whole piece for none; nothing for a phrase the piece does not have.</summary>
    public static string? Place(int? phrase) => phrase switch
    {
        null => Whole,
        >= 1 and <= 4 => $"Фраза {phrase}, такты {Bars[phrase.Value - 1]}",
        _ => null,
    };

    public const string Told = """
        Пьеса «Вечерняя прогулка» (выдумана для пробы), ля минор, 3/4, 16 тактов, фортепиано.
        Фразы (поставил музыкант): 1, такты 1–4; 2, такты 5–8; 3, такты 9–12; 4, такты 13–16.
        Правая рука: 1: E5 D5 C5 | 2: B4 C5 A4 | 3: E5 D5 C5 | 4: B4 (половинная с точкой) | 5: C5 D5 E5 | 6: F5 E5 D5 | 7: E5 D5 B4 | 8: A4 (половинная с точкой).
        Левая рука: 1: A2 C3 E3 | 2: D3 F3 A3 | 3: A2 C3 E3 | 4: E3 G#3 B3 | 5: A2 C3 E3 | 6: D3 F3 A3 | 7: E3 G#3 B3 | 8: A2 E3 A3.
        Такты 9–16 повторяют 1–8 октавой ниже.
        Приложение определило: размер 3/4; повтор 1–8 в 9–16. Приложение предполагает: тональность ля минор; в тактах 4 и 7 доминанта, ми мажор; в такте 8 она разрешается в ля минор.
        Музыкант остановился на фразе 2. Последний вопрос ассистенту: почему бас в такте 7 держит напряжение? Ответ: соль-диез в левой руке тянет к ля, а разрешение приходит только в такте 8.
        """;
}