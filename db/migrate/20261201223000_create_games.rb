class CreateGames < ActiveRecord::Migration[8.1]
  def change
    # Una partida: un jugador jugando un críptico. Se crea al asignarle el críptico
    # (pending) y el reloj arranca recién cuando aprieta Jugar (in_progress).
    create_table :games do |t|
      t.references :player, null: false, foreign_key: true
      t.references :cryptic, null: false, foreign_key: true
      t.string :status, null: false, default: "pending"
      t.datetime :started_at                          # al apretar Jugar
      t.datetime :solved_at                           # al acertar
      t.integer :attempts_count, null: false, default: 0 # respuestas enviadas (máx. 5)
      t.integer :hints_used, null: false, default: 0     # pistas pedidas (máx. 4)
      t.integer :points                               # se guardan al terminar; no se recalculan

      t.timestamps
    end

    # Cada críptico se juega una sola vez por jugador.
    add_index :games, [ :player_id, :cryptic_id ], unique: true
    # Para la tabla de posiciones y la racha: partidas resueltas por fecha.
    add_index :games, [ :status, :solved_at ]

    add_check_constraint :games, "status IN ('pending', 'in_progress', 'solved', 'surrendered')",
                         name: "games_status_check"
    add_check_constraint :games, "attempts_count BETWEEN 0 AND 5", name: "games_attempts_range"
    add_check_constraint :games, "hints_used BETWEEN 0 AND 4", name: "games_hints_range"

    # El reloj arranca al apretar Jugar: solo la pendiente no tiene started_at.
    add_check_constraint :games, "(status = 'pending') = (started_at IS NULL)",
                         name: "games_started_at_matches_status"
    # Solo la resuelta tiene solved_at, y nunca antes de empezar.
    add_check_constraint :games, "(status = 'solved') = (solved_at IS NOT NULL)",
                         name: "games_solved_at_matches_status"
    add_check_constraint :games, "solved_at IS NULL OR solved_at >= started_at",
                         name: "games_solved_after_started"
    # Puntos: abiertas sin puntos, resuelta 10 o más, rendida 0.
    add_check_constraint :games,
                         "(status IN ('pending', 'in_progress') AND points IS NULL) OR " \
                         "(status = 'solved' AND points >= 10) OR " \
                         "(status = 'surrendered' AND points = 0)",
                         name: "games_points_match_status"
  end
end
