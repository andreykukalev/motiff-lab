using System.Globalization;

namespace MotiffLab.MusicCore.Tests;

public class LanguagesTests
{
    [Theory]
    [InlineData("ru", TextLanguage.Russian)]
    [InlineData("ru-BY", TextLanguage.Russian)]
    [InlineData("RU_ru", TextLanguage.Russian)]
    [InlineData("en-GB", TextLanguage.English)]
    [InlineData("run", TextLanguage.English)]
    [InlineData("ja", TextLanguage.English)]
    [InlineData("", TextLanguage.English)]
    [InlineData(null, TextLanguage.English)]
    public void A_tag_gives_its_language_and_English_where_the_texts_are_not_there(string? tag, TextLanguage expected) =>
        Assert.Equal(expected, Languages.Of(tag));

    [Fact]
    public void Every_language_has_the_tag_of_its_name()
    {
        Assert.Equal(Enum.GetValues<TextLanguage>(), Languages.Tags.Select(Languages.Of));
        Assert.All(Enum.GetValues<TextLanguage>(), language => Assert.Equal(language.ToString(), CultureInfo.GetCultureInfo(language.Tag()).EnglishName));
    }
}
