require "test_helper"

# Fixtures (test/fixtures/games.yml):
#   MATE:   Pedrito lo tiene sin empezar (pending), Ñandú lo resolvió en 40 s.
#   CAMISA: Ñandú se rindió.
class CrypticStatsTest < ActiveSupport::TestCase
  setup do
    @mate = cryptics(:mate)
    @camisa = cryptics(:camisa)
  end

  def stats_for(cryptic)
    CrypticStats.for([ cryptic.id ])[cryptic.id]
  end

  test "veces jugado no cuenta las partidas que no empezaron" do
    assert_equal 1, stats_for(@mate).played_count
  end

  test "un críptico resuelto en todas sus partidas terminadas tiene 100 %" do
    stats = stats_for(@mate)

    assert_equal 100, stats.solved_percentage
    assert_equal 40, stats.average_seconds
  end

  test "un críptico en el que todos se rindieron tiene 0 % y no tiene tiempo promedio" do
    stats = stats_for(@camisa)

    assert_equal 1, stats.played_count
    assert_equal 0, stats.solved_percentage
    assert_nil stats.average_seconds
  end

  test "el porcentaje es sobre las terminadas: las que están en curso no cuentan" do
    # Ofensivo: Pedrito ya tiene una sin terminar (MATE) y la base admite una sola por jugador.
    in_progress = Game.create!(player: players(:ofensivo), cryptic: @camisa, status: :in_progress, started_at: 1.minute.ago)

    stats = stats_for(@camisa)

    assert_equal 2, stats.played_count, "la que está en curso sí cuenta como jugada"
    assert_equal 1, stats.finished_count
    assert_equal 0, stats.solved_percentage
    assert in_progress.persisted?
  end

  test "el tiempo promedio es el de las resueltas" do
    started = 2.hours.ago
    Game.create!(player: players(:ofensivo), cryptic: @mate, status: :solved,
                 started_at: started, solved_at: started + 80.seconds, attempts_count: 1, points: 100)

    stats = stats_for(@mate)

    assert_equal 60, stats.average_seconds # (40 + 80) / 2
    assert_equal 100, stats.solved_percentage
  end

  test "un críptico que nunca se jugó no tiene datos (no es 0 %)" do
    Game.delete_all

    stats = stats_for(@mate)

    assert_equal 0, stats.played_count
    assert_not stats.played?
    assert_nil stats.solved_percentage
    assert_nil stats.average_seconds
  end

  test "calcula varios crípticos en una sola consulta" do
    queries = 0
    counter = ->(*, payload) { queries += 1 unless payload[:name] == "SCHEMA" }

    stats = ActiveSupport::Notifications.subscribed(counter, "sql.active_record") do
      CrypticStats.for([ @mate.id, @camisa.id ])
    end

    assert_equal 1, queries
    assert_equal 100, stats[@mate.id].solved_percentage
    assert_equal 0, stats[@camisa.id].solved_percentage
  end
end
