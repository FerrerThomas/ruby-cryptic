# Estadísticas de un críptico, calculadas a partir de sus partidas (para el backend).
#
#   stats = CrypticStats.for([ cryptic.id ])[cryptic.id]
#   stats.played_count        # => 12  veces jugado
#   stats.solved_percentage   # => 75  % resuelto
#   stats.average_seconds     # => 84  tiempo promedio de los que lo resolvieron
#
# - Jugado: partidas en las que el jugador apretó Jugar. Las «pending» no cuentan:
#   todavía no vio el enunciado.
# - % resuelto: resueltas / terminadas (resueltas + rendidas). Las que están en curso
#   no cuentan porque todavía no se sabe cómo terminan.
# - Tiempo promedio: solo de las resueltas, desde que apretó Jugar hasta que acertó.
#
# Data.define arma una clase chiquita e inmutable con esos cuatro campos (Ruby 3.2+).
CrypticStats = Data.define(:played_count, :solved_count, :finished_count, :average_seconds) do
  def self.empty
    new(played_count: 0, solved_count: 0, finished_count: 0, average_seconds: nil)
  end

  # Las estadísticas de varios crípticos con UNA sola consulta (GROUP BY cryptic_id),
  # en vez de una consulta por críptico. Devuelve { cryptic_id => CrypticStats };
  # un críptico que nunca se jugó devuelve CrypticStats.empty.
  def self.for(cryptic_ids)
    rows = Game.where(cryptic_id: cryptic_ids).where.not(status: :pending).group(:cryptic_id).pluck(
      :cryptic_id,
      Arel.sql("COUNT(*)"),
      Arel.sql("SUM(CASE WHEN status = 'solved' THEN 1 ELSE 0 END)"),
      Arel.sql("SUM(CASE WHEN status IN ('solved', 'surrendered') THEN 1 ELSE 0 END)"),
      # julianday (de SQLite) da la fecha en días con decimales: la resta × 86400 son segundos.
      Arel.sql("AVG(CASE WHEN status = 'solved' THEN (julianday(solved_at) - julianday(started_at)) * 86400 END)")
    )

    stats = rows.to_h do |cryptic_id, played, solved, finished, average|
      [ cryptic_id, new(played_count: played, solved_count: solved, finished_count: finished,
                        average_seconds: average&.round) ]
    end
    stats.default = empty
    stats
  end

  def played?
    played_count.positive?
  end

  # nil si ninguna partida terminó todavía (no es 0 %: no hay datos).
  def solved_percentage
    return if finished_count.zero?

    (solved_count * 100.0 / finished_count).round
  end
end
