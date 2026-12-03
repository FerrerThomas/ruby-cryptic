require "test_helper"

class Admin::Players::BlocksControllerTest < ActionDispatch::IntegrationTest
  test "el admin bloquea a un jugador y vuelve al listado" do
    sign_in_as(users(:one))
    nandu = players(:nandu)

    post admin_player_block_path(nandu)

    assert_redirected_to admin_players_path
    assert nandu.reload.blocked?
    assert BlockedName.include?("Ñandú"), "nadie puede volver a elegir su nombre"
    follow_redirect!
    assert_select ".alert", text: /Se bloqueó a «Ñandú»/
  end

  test "bloquear a alguien que ya está bloqueado no da error (por ejemplo, desde una página vieja)" do
    sign_in_as(users(:one))

    assert_no_difference -> { BlockedName.count } do
      post admin_player_block_path(players(:ofensivo))
    end

    assert_redirected_to admin_players_path
    assert players(:ofensivo).reload.blocked?
  end

  test "el admin desbloquea a un jugador" do
    sign_in_as(users(:one))
    ofensivo = players(:ofensivo)

    delete admin_player_block_path(ofensivo)

    assert_redirected_to admin_players_path
    assert_not ofensivo.reload.blocked?
    assert_not BlockedName.include?("NombreFeo"), "su nombre se libera"
  end

  test "un jugador bloqueado desaparece de la tabla de posiciones" do
    sign_in_as(users(:one))

    post admin_player_block_path(players(:nandu))

    get leaderboard_path(tab: "historico")
    assert_select ".leaderboard__name", text: /Ñandú/, count: 0
  end

  test "el editor de puntajes no puede bloquear ni desbloquear" do
    sign_in_as(users(:two))

    post admin_player_block_path(players(:nandu))
    assert_redirected_to admin_root_path
    assert_not players(:nandu).reload.blocked?

    delete admin_player_block_path(players(:ofensivo))
    assert_redirected_to admin_root_path
    assert players(:ofensivo).reload.blocked?
  end

  test "sin sesión no se puede" do
    post admin_player_block_path(players(:nandu))
    assert_redirected_to new_session_path
    assert_not players(:nandu).reload.blocked?

    delete admin_player_block_path(players(:ofensivo))
    assert_redirected_to new_session_path
    assert players(:ofensivo).reload.blocked?
  end
end
