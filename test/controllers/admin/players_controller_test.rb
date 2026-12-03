require "test_helper"

class Admin::PlayersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:one)
    @editor = users(:two)
  end

  # --- Permisos: solo admins ---

  test "sin sesión redirige al login" do
    get admin_players_path

    assert_redirected_to new_session_path
  end

  test "el editor de puntajes no puede entrar aunque escriba la URL a mano" do
    sign_in_as(@editor)

    get admin_players_path

    assert_redirected_to admin_root_path
  end

  test "el menú muestra Jugadores al admin y no al editor" do
    sign_in_as(@admin)
    get admin_root_path
    assert_select "nav a[href=?]", admin_players_path

    sign_out
    sign_in_as(@editor)
    get admin_root_path
    assert_select "nav a[href=?]", admin_players_path, count: 0
  end

  # --- Listado ---

  test "lista a todos los jugadores, también los bloqueados, con su puntaje y su racha" do
    sign_in_as(@admin)

    get admin_players_path

    assert_response :success
    assert_select "tbody tr", Player.count
    assert_select "tr##{dom_id(players(:nandu))}" do
      assert_select "th", text: "Ñandú"
      assert_select "td", text: "80" # puntos: MATE resuelto
      assert_select "td", text: "1", count: 2 # racha actual y mejor racha
      assert_select ".badge", text: "Activo"
      assert_select "form[action=?] button", admin_player_block_path(players(:nandu)), text: /Bloquear/
    end
    assert_select "tr##{dom_id(players(:ofensivo))}" do
      assert_select ".badge", text: "Bloqueado"
      assert_select "form[action=?] button", admin_player_block_path(players(:ofensivo)), text: /Desbloquear/
    end
  end

  test "ordena por nombre sin distinguir mayúsculas, con la Ñ junto a la N" do
    sign_in_as(@admin)
    Player.create!(name: "alberto")
    Player.create!(name: "Zoe")
    Player.create!(name: "Oscar")

    get admin_players_path

    names = css_select("tbody th").map { |cell| cell.text.strip.lines.first.strip }
    assert_equal %w[alberto NombreFeo Ñandú Oscar Pedrito Zoe], names
  end

  test "si un bloqueado se cambió el nombre, muestra el nombre que se le bloqueó" do
    sign_in_as(@admin)
    players(:ofensivo).update!(name: "NombreLindo")

    get admin_players_path

    assert_select "tr##{dom_id(players(:ofensivo))} th", text: /NombreLindo\s*Nombre bloqueado: NombreFeo/
  end

  test "muestra cuándo se reinició la tabla por última vez" do
    sign_in_as(@admin)

    get admin_players_path
    assert_select "#leaderboard-reset", text: /Último reinicio:\s*nunca/

    Setting.current.reset_leaderboard!(Time.zone.local(2026, 12, 9, 15, 30))
    get admin_players_path
    assert_select "#leaderboard-reset", text: /9 de diciembre de 2026 15:30/
  end
end
