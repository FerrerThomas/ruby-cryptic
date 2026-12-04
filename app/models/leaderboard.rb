# La tabla de posiciones (#19). Es un objeto Ruby común (no tiene tabla): arma las filas
# con una sola consulta que agrupa por jugador sus partidas resueltas.
#
#   board = Leaderboard.new(tab: "historico", difficulty: Difficulty.find_by(key: "facil"))
#   board.top              # => las primeras 20 filas
#   board.row_for(player)  # => la fila de ese jugador, con su posición, o nil si no aparece
#
# Reglas (enunciado, «Tabla de posiciones»):
# - «Esta semana» e «Histórico» ordenan por puntos y, si empatan, por menor tiempo promedio.
#   «Esta semana» cuenta lo resuelto desde el lunes a las 00:00 (hora Argentina).
# - «Mejores rachas» ordena por la racha activa (la que sigue viva hoy) y, si empatan, por la
#   mejor racha.
# - El filtro por dificultad es solo para las pestañas de puntos.
# - Los jugadores bloqueados no aparecen.
# - Si el admin reinició la tabla (#24, Setting#reset_leaderboard!), las pestañas de puntos
#   solo cuentan lo resuelto desde el reinicio. «Mejores rachas» no cambia: la racha es del
#   jugador y también es el bonus de su puntaje.
# Aparece quien resolvió al menos un críptico en esa pestaña (y dificultad). Los números de
# cada fila (resueltos, tiempo promedio, % sin pistas) son de esas mismas partidas.
class Leaderboard
  TABS = { "semana" => "Esta semana", "historico" => "Histórico", "rachas" => "Mejores rachas" }.freeze
  DEFAULT_TAB = "semana"
  TOP = 20

  # Segundos entre que apretó Jugar y que acertó (SQLite guarda las fechas como texto).
  ELAPSED_SECONDS = "(julianday(games.solved_at) - julianday(games.started_at)) * 86400.0".freeze

  Row = Data.define(:position, :player, :points, :solved, :average_seconds, :without_hints_percent,
                    :current_streak, :best_streak)

  attr_reader :tab, :difficulty

  def initialize(tab: DEFAULT_TAB, difficulty: nil, now: Time.current, reset_at: Setting.current.leaderboard_reset_at)
    @tab = TABS.key?(tab) ? tab : DEFAULT_TAB
    @difficulty = difficulty if points_tab?
    @now = now
    @reset_at = reset_at
  end

  def points_tab?
    tab != "rachas"
  end

  # ¿Las partidas se cuentan desde el reinicio? (para el aviso de tabla vacía)
  def since_reset?
    @reset_at.present? && counted_since == @reset_at
  end

  # Todas las filas en orden, con su posición. Se cargan todas para poder dar la posición
  # del jugador actual aunque no esté entre los primeros 20.
  def rows
    @rows ||= ranked_players.each_with_index.map { |player, index| build_row(player, index + 1) }
  end

  def top
    rows.first(TOP)
  end

  def row_for(player)
    rows.find { |row| row.player.id == player.id } if player
  end

  # Desde cuándo cuentan las partidas: el lunes en «Esta semana» y el reinicio en las
  # pestañas de puntos; si hay los dos, el más reciente. nil: todas.
  def counted_since
    return unless points_tab?

    [ (@now.beginning_of_week if tab == "semana"), @reset_at ].compact.max
  end

  private
    def ranked_players
      relation = Player.unblocked.with_current_streak(@now.to_date)
      relation = difficulty ? relation.joins(games: :cryptic).where(cryptics: { difficulty_id: difficulty.id }) : relation.joins(:games)
      relation = relation.where(games: { solved_at: counted_since.. }) if counted_since

      relation.merge(Game.solved)
              .select("SUM(games.points) AS total_points", "COUNT(games.id) AS solved_count",
                      "AVG(#{ELAPSED_SECONDS}) AS average_seconds",
                      "SUM(CASE WHEN games.hints_used = 0 THEN 1 ELSE 0 END) AS without_hints_count")
              .group("players.id")
              .order(Arel.sql(order_sql))
    end

    # El último criterio (el id) solo deja fijo el orden si todo lo demás empata.
    def order_sql
      if points_tab?
        "total_points DESC, average_seconds ASC, players.id ASC"
      else
        "current_streak_days DESC, players.best_streak_days DESC, players.id ASC"
      end
    end

    def build_row(player, position)
      solved = player.solved_count.to_i

      Row.new(position: position, player: player, points: player.total_points.to_i, solved: solved,
              average_seconds: player.average_seconds.to_f.round,
              without_hints_percent: (player.without_hints_count.to_i * 100.0 / solved).round,
              current_streak: player.current_streak_days.to_i, best_streak: player.best_streak_days)
    end
end
