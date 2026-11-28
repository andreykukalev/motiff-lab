using MotiffLab.MusicCore.Projects.Playlists;

namespace MotiffLab.MusicCore.Tests.Projects.Playlists;

/// <summary>
/// The playlists moved from the pieces' "metadata"."playlists" into the playlists file (version 1.7, the score-reading
/// spec 6.1: «существующие плейлисты из свойств пьес переносятся в новые записи при первом запуске, ничего не теряется»),
/// and later from each piece that comes to the device still naming them (p-4 review 1, finding 1).
/// </summary>
public class PlaylistsMigrationTests
{
    /// <summary>The library as it lists the pieces, from A by title, each with the playlists its properties name.</summary>
    private static readonly (string, IReadOnlyList<string>)[] s_library =
    [
        ("p_air", ["Бах", "Концерт"]),
        ("p_ballade", ["Концерт"]),
        ("p_invention", ["бах ", "  "]),
        ("p_nocturne", []),
        ("p_prelude", ["БАХ", "Экзамен"]),
    ];

    [Fact]
    public void Every_piece_stays_on_every_playlist_it_named_in_the_order_the_library_lists_them()
    {
        LibraryPlaylists moved = LibraryPlaylists.None.Moved(s_library);

        Assert.Equal(["Бах", "Концерт", "Экзамен"], moved.All.Select(static playlist => playlist.Name));
        Assert.Equal(["p_air", "p_invention", "p_prelude"], moved.Named("Бах")!.Pieces);
        Assert.Equal(["p_air", "p_ballade"], moved.Named("Концерт")!.Pieces);
        Assert.Equal(["p_prelude"], moved.Named("Экзамен")!.Pieces);
    }

    [Fact]
    public void A_playlists_id_is_of_its_name_so_two_devices_moving_the_same_pieces_make_the_same_playlists()
    {
        LibraryPlaylists here = LibraryPlaylists.None.Moved(s_library);
        LibraryPlaylists there = LibraryPlaylists.None.Moved(s_library.Reverse());

        Assert.Equal(here.Named("Бах")!.Id, there.Named("бах")!.Id);
        Assert.Equal(here.All.Select(static playlist => playlist.Id).Order(), there.All.Select(static playlist => playlist.Id).Order());
        Assert.All(here.All, static playlist => Assert.Matches("^list_[0-9a-f]{32}$", playlist.Id));
        MergedPlaylists merged = PlaylistsMerge.Merged(here, there, null);
        Assert.Single(merged.Playlists.All, static playlist => playlist.Name == "Бах");
        Assert.Empty(merged.Conflicts);
    }

    [Fact]
    public void A_library_whose_pieces_name_no_playlist_has_none()
    {
        Assert.Empty(LibraryPlaylists.None.Moved([("p_nocturne", [])]).All);
    }

    [Fact]
    public void A_piece_that_comes_later_goes_at_the_end_of_a_playlist_of_its_name_once_and_a_new_name_comes_at_the_end()
    {
        LibraryPlaylists first = LibraryPlaylists.None.Moved(s_library);
        LibraryPlaylists played = first.Removed(first.Named("Концерт")!.Id, ["p_ballade"]);

        LibraryPlaylists later = played.Moved([("p_suite", ["концерт", "Сюиты"]), ("p_air", ["Бах"])]);

        Assert.Equal(["Бах", "Концерт", "Экзамен", "Сюиты"], later.All.Select(static playlist => playlist.Name));
        Assert.Equal(["p_air", "p_suite"], later.Named("Концерт")!.Pieces);
        Assert.Equal(["p_air", "p_invention", "p_prelude"], later.Named("Бах")!.Pieces);
        Assert.Equal(first.Named("Бах")!.Id, later.Named("Бах")!.Id);
        Assert.Equal(LibraryPlaylists.None.Moved([("p_suite", ["Сюиты"])]).Named("Сюиты")!.Id, later.Named("Сюиты")!.Id);
    }
}