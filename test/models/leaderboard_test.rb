require "test_helper"

class LeaderboardTest < ActiveSupport::TestCase
  setup do
    Game.delete_all # sin las partidas de los fixtures, para controlar cada número
    @now = Time.zone.local(2026, 12, 9, 15) # miércoles: la semana empezó el lunes 7
  end

  # El que tiene más puntos es el más lento: así el test falla si el tiempo se mirara antes
  # que los puntos.
  test "ordena por puntos antes que por tiempo" do
    a, b, c = players_named("Ana", "Beto", "Cami")
    solve(b, points: 200, seconds: 30)
    solve(a, points: 300, seconds: 600)
    solve(c, points: 100, seconds: 10)

    assert_equal [ [ 1, "Ana" ], [ 2, "Beto" ], [ 3, "Cami" ] ], board.rows.map { |row| [ row.position, row.player.name ] }
  end

  test "si empatan en puntos, va primero el de menor tiempo promedio" do
    lento, rapido = players_named("Lento", "Rápido")
    solve(lento, points: 100, seconds: 120)
    solve(rapido, points: 100, seconds: 60)

    assert_equal %w[Rápido Lento], board.rows.map { |row| row.player.name }
  end

  test "cuenta resueltos, tiempo promedio y porcentaje sin pistas; las rendidas no suman" do
    player = players_named("Ana").first
    solve(player, points: 100, seconds: 60, hints: 0)
    solve(player, points: 50, seconds: 120, hints: 2)
    player.games.create!(cryptic: new_cryptic, status: :surrendered, started_at: @now - 1.hour, points: 0)

    row = board.rows.first
    assert_equal [ 150, 2, 90, 50 ], [ row.points, row.solved, row.average_seconds, row.without_hints_percent ]
  end

  test "«Esta semana» cuenta lo resuelto desde el lunes a las 00:00 (hora Argentina)" do
    player = players_named("Ana").first
    solve(player, points: 100, at: Time.zone.local(2026, 12, 7, 0, 30))  # lunes
    solve(player, points: 40, at: Time.zone.local(2026, 12, 6, 23, 30))  # domingo anterior

    assert_equal 100, board(tab: "semana").rows.first.points
    assert_equal 140, board(tab: "historico").rows.first.points
  end

  test "el filtro de dificultad cuenta solo las partidas de esa dificultad" do
    a, b = players_named("Ana", "Beto")
    solve(a, points: 100, difficulty: :facil)
    solve(a, points: 200, difficulty: :medio)
    solve(b, points: 300, difficulty: :facil)

    rows = board(tab: "historico", difficulty: difficulties(:medio)).rows
    assert_equal [ [ "Ana", 200, 1 ] ], rows.map { |row| [ row.player.name, row.points, row.solved ] }
  end

  test "la pestaña de rachas no usa el filtro de dificultad" do
    assert_nil board(tab: "rachas", difficulty: difficulties(:medio)).difficulty
  end

  test "los bloqueados no aparecen" do
    solve(players(:ofensivo), points: 500)
    solve(players_named("Ana").first, points: 10)

    assert_equal [ "Ana" ], board.rows.map { |row| row.player.name }
  end

  test "no aparece quien no resolvió ninguno en esa pestaña" do
    players(:pedrito).games.create!(cryptic: new_cryptic, status: :surrendered, started_at: @now - 1.hour, points: 0)

    assert_empty board.rows
  end

  test "«Mejores rachas» ordena por la racha activa y, si empatan, por la mejor racha" do
    viva, cortada, viva_mejor = players_named("Viva", "Cortada", "VivaMejor")
    [ viva, cortada, viva_mejor ].each { |player| solve(player, points: 100) }
    viva.update!(streak_days: 3, best_streak_days: 3, last_played_on: @now.to_date)
    cortada.update!(streak_days: 5, best_streak_days: 7, last_played_on: @now.to_date - 3) # se cortó: activa 0
    viva_mejor.update!(streak_days: 3, best_streak_days: 5, last_played_on: @now.to_date - 1)

    rows = board(tab: "rachas").rows
    assert_equal %w[VivaMejor Viva Cortada], rows.map { |row| row.player.name }
    assert_equal [ 3, 3, 0 ], rows.map(&:current_streak)
    assert_equal [ 5, 3, 7 ], rows.map(&:best_streak)
  end

  test "top trae los primeros 20 y row_for da la posición aunque esté más abajo" do
    players = (1..21).map { |number| Player.create!(name: format("Jugador%02d", number)) }
    players.each_with_index { |player, index| solve(player, points: 1000 - index * 10, cryptic: cryptics(:mate)) }

    assert_equal 20, board.top.size
    assert_equal 21, board.row_for(players.last).position
    assert_nil board.row_for(players(:pedrito))
    assert_nil board.row_for(nil)
  end

  test "una pestaña desconocida muestra «Esta semana»" do
    assert_equal "semana", board(tab: "cualquiera").tab
  end

  # --- Reinicio de la tabla (#24) ---

  test "después de un reinicio, Histórico solo cuenta lo resuelto desde el reinicio" do
    antes, despues = players_named("Antes", "Después")
    solve(antes, points: 500, at: @now - 3.days)
    solve(despues, points: 100, at: @now - 1.hour)
    solve(antes, points: 50, at: @now - 30.minutes)

    rows = board(tab: "historico", reset_at: @now - 2.hours).rows

    assert_equal [ [ "Después", 100, 1 ], [ "Antes", 50, 1 ] ], rows.map { |row| [ row.player.name, row.points, row.solved ] }
  end

  test "quien no resolvió nada desde el reinicio no aparece en las pestañas de puntos" do
    ana = players_named("Ana").first
    solve(ana, points: 500, at: @now - 3.hours)

    assert_empty board(tab: "historico", reset_at: @now - 1.hour).rows
  end

  test "Esta semana cuenta desde el reinicio o desde el lunes, el que sea más reciente" do
    ana = players_named("Ana").first
    solve(ana, points: 100, at: Time.zone.local(2026, 12, 7, 12)) # lunes
    solve(ana, points: 10, at: Time.zone.local(2026, 12, 9, 12))  # miércoles

    assert_equal 10, board(reset_at: Time.zone.local(2026, 12, 8, 10)).rows.first.points, "reinicio el martes"
    assert_equal 110, board(reset_at: Time.zone.local(2026, 12, 1)).rows.first.points, "reinicio la semana pasada"
  end

  test "el reinicio no cambia «Mejores rachas»" do
    ana = players_named("Ana").first
    solve(ana, points: 100, at: @now - 3.days)

    rows = board(tab: "rachas", reset_at: @now - 1.hour).rows

    assert_equal [ [ "Ana", 100 ] ], rows.map { |row| [ row.player.name, row.points ] }
  end

  test "since_reset? dice si la tabla cuenta desde el reinicio" do
    assert board(tab: "historico", reset_at: @now - 1.hour).since_reset?
    assert_not board(tab: "historico").since_reset?
    assert_not board(tab: "semana", reset_at: @now - 1.month).since_reset?, "el lunes es más reciente que el reinicio"
    assert_not board(tab: "rachas", reset_at: @now - 1.hour).since_reset?
  end

  test "por defecto toma el reinicio de la configuración" do
    Setting.current.reset_leaderboard!(@now - 1.hour)

    assert Leaderboard.new(tab: "historico", now: @now).since_reset?
  end

  private
    def board(tab: "semana", difficulty: nil, reset_at: nil)
      Leaderboard.new(tab: tab, difficulty: difficulty, now: @now, reset_at: reset_at)
    end

    def players_named(*names)
      names.map { |name| Player.create!(name: name) }
    end

    # Una copia válida de MATE con la dificultad pedida (una partida por críptico y jugador).
    def new_cryptic(difficulty = :facil)
      cryptics(:mate).dup.tap do |cryptic|
        cryptic.source_id = "test-#{SecureRandom.hex(4)}"
        cryptic.difficulty = difficulties(difficulty)
        cryptic.save!
      end
    end

    def solve(player, points:, seconds: 60, hints: 0, at: @now - 1.hour, difficulty: :facil, cryptic: nil)
      player.games.create!(cryptic: cryptic || new_cryptic(difficulty), status: :solved, started_at: at - seconds,
                           solved_at: at, hints_used: hints, points: points)
    end
end
