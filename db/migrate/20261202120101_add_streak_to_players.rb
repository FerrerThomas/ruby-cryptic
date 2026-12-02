class AddStreakToPlayers < ActiveRecord::Migration[8.1]
  def change
    # Racha: días seguidos (hora Argentina) en los que el jugador resolvió al menos un
    # críptico. La actualiza StreakTracker al acertar.
    add_column :players, :streak_days, :integer, null: false, default: 0      # la racha que termina en last_played_on
    add_column :players, :best_streak_days, :integer, null: false, default: 0 # la más larga que tuvo
    add_column :players, :last_played_on, :date                              # último día en que resolvió uno (nil: nunca)

    add_check_constraint :players, "streak_days >= 0", name: "players_streak_days_not_negative"
    add_check_constraint :players, "best_streak_days >= streak_days", name: "players_best_streak_at_least_current"
    # Nunca jugó: racha 0 y sin fecha. Jugó: racha de al menos 1 y con fecha.
    add_check_constraint :players, "(last_played_on IS NULL) = (streak_days = 0)", name: "players_streak_matches_last_played"

    # Tipos: SQLite no los impone (guardaría "muchos" en una columna integer o "ayer" en
    # una date). typeof() exige enteros, y date(x) IS x exige una fecha válida AAAA-MM-DD
    # (IS, y no =, para que NULL también pase).
    add_check_constraint :players, "typeof(streak_days) = 'integer' AND typeof(best_streak_days) = 'integer'",
                         name: "players_streak_days_are_integers"
    add_check_constraint :players, "date(last_played_on) IS last_played_on", name: "players_last_played_on_is_a_date"
  end
end
