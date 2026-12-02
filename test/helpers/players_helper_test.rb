require "test_helper"

class PlayersHelperTest < ActionView::TestCase
  test "una casilla por caracter, en mayúsculas, y un hueco entre palabras" do
    html = Nokogiri::HTML.fragment(player_name_tiles("Ñandú Veloz"))

    assert_equal %w[Ñ A N D Ú V E L O Z], html.css(".player-tiles__tile.is-filled").map(&:text)
    assert_equal 1, html.css(".player-tiles__gap").size
  end

  test "sin nombre muestra casillas vacías hasta el mínimo" do
    html = Nokogiri::HTML.fragment(player_name_tiles(nil))

    assert_equal Player::NAME_LENGTH.min, html.css(".player-tiles__tile:not(.is-filled)").size
  end

  test "la enumeración cuenta los caracteres de cada palabra" do
    assert_equal "(5, 5)", player_name_enumeration("Ñandú Veloz")
    assert_equal "(7)", player_name_enumeration("Troll99")
    assert_nil player_name_enumeration("")
  end
end
