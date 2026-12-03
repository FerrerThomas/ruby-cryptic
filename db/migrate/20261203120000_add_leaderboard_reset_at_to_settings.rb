class AddLeaderboardResetAtToSettings < ActiveRecord::Migration[8.1]
  def change
    # Cuándo se reinició la tabla de posiciones por última vez (nil: nunca). La tabla solo
    # cuenta los crípticos resueltos desde ese momento; las partidas no se borran.
    add_column :settings, :leaderboard_reset_at, :datetime

    # Tipo: SQLite no lo impone (guardaría "ayer" en una columna datetime). julianday()
    # devuelve NULL si el texto no es una fecha y hora válida.
    add_check_constraint :settings, "leaderboard_reset_at IS NULL OR julianday(leaderboard_reset_at) IS NOT NULL",
                         name: "settings_leaderboard_reset_at_is_a_datetime"
  end
end
