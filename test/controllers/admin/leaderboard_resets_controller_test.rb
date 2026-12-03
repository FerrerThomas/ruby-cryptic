require "test_helper"

class Admin::LeaderboardResetsControllerTest < ActionDispatch::IntegrationTest
  test "el admin reinicia la tabla: guarda el momento y no borra partidas" do
    sign_in_as(users(:one))

    freeze_time do
      assert_no_difference -> { Game.count } do
        post admin_leaderboard_reset_path
      end

      assert_redirected_to admin_players_path
      assert_equal Time.current, Setting.current.leaderboard_reset_at
    end
  end

  test "después del reinicio, Histórico queda vacío hasta que alguien resuelva uno" do
    sign_in_as(users(:one))

    post admin_leaderboard_reset_path

    get leaderboard_path(tab: "historico")
    assert_select ".leaderboard", 0
    assert_select ".leaderboard-empty", text: /Todavía nadie resolvió un críptico desde que se reinició la tabla/
  end

  test "el editor de puntajes no puede reiniciar la tabla" do
    sign_in_as(users(:two))

    post admin_leaderboard_reset_path

    assert_redirected_to admin_root_path
    assert_nil Setting.current.leaderboard_reset_at
  end

  test "sin sesión no se puede" do
    post admin_leaderboard_reset_path

    assert_redirected_to new_session_path
    assert_nil Setting.current.leaderboard_reset_at
  end
end
