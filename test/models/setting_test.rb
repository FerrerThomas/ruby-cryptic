require "test_helper"

class SettingTest < ActiveSupport::TestCase
  # --- Reinicio de la tabla de posiciones (#24) ---

  test "reset_leaderboard! guarda el momento del reinicio y no borra partidas" do
    setting = Setting.current
    now = Time.zone.local(2026, 12, 9, 15)
    assert_nil setting.leaderboard_reset_at, "nunca se reinició"

    assert_no_difference -> { Game.count } do
      setting.reset_leaderboard!(now)
    end

    assert_equal now, setting.reload.leaderboard_reset_at
  end

  test "la base rechaza un reinicio que no es una fecha y hora" do
    id = Setting.current.id

    # SQL a mano: el modelo convertiría "ayer" en nil antes de guardarlo.
    assert_raises(ActiveRecord::CheckViolation) { Setting.where(id: id).update_all("leaderboard_reset_at = 'ayer'") }
  end
end
