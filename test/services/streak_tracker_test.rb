require "test_helper"

class StreakTrackerTest < ActiveSupport::TestCase
  setup do
    @player = Player.create!(name: "Rachero")
    @today = Date.new(2026, 12, 10)
  end

  # --- days_if_played: cuántos días de racha, contando ese día (para el puntaje) ---

  test "si nunca resolvió, resolver hoy da 1 día" do
    assert_equal 1, StreakTracker.days_if_played(@player, on: @today)
  end

  test "si resolvió ayer, la racha sigue y suma hoy" do
    @player.update!(streak_days: 3, best_streak_days: 3, last_played_on: @today - 1)

    assert_equal 4, StreakTracker.days_if_played(@player, on: @today)
  end

  test "si ya resolvió hoy, la racha no cambia: mismo bonus todo el día" do
    @player.update!(streak_days: 3, best_streak_days: 3, last_played_on: @today)

    assert_equal 3, StreakTracker.days_if_played(@player, on: @today)
  end

  test "si pasó un día sin resolver, la racha se perdió y arranca en 1" do
    @player.update!(streak_days: 7, best_streak_days: 7, last_played_on: @today - 2)

    assert_equal 1, StreakTracker.days_if_played(@player, on: @today)
  end

  # --- record!: al acertar, guarda la racha ---

  test "record! guarda la racha, el día y la mejor racha, y devuelve los días" do
    assert_equal 1, StreakTracker.record!(@player, on: @today - 1)
    assert_equal 2, StreakTracker.record!(@player, on: @today)
    assert_equal 2, StreakTracker.record!(@player, on: @today), "el segundo del día no suma"

    @player.reload
    assert_equal 2, @player.streak_days
    assert_equal 2, @player.best_streak_days
    assert_equal @today, @player.last_played_on
  end

  test "si corta la racha, la mejor racha queda guardada" do
    @player.update!(streak_days: 5, best_streak_days: 5, last_played_on: @today - 3)

    StreakTracker.record!(@player, on: @today)

    @player.reload
    assert_equal 1, @player.streak_days
    assert_equal 5, @player.best_streak_days
  end

  test "record! con un día anterior al último registrado no toca la racha" do
    StreakTracker.record!(@player, on: @today - 1)
    StreakTracker.record!(@player, on: @today)

    assert_equal 2, StreakTracker.record!(@player, on: @today - 1), "ya estaba contado"
    @player.reload
    assert_equal 2, @player.streak_days
    assert_equal @today, @player.last_played_on
  end

  test "una partida empezada ayer y resuelta hoy cuenta para hoy" do
    started = Time.zone.local(2026, 12, 9, 23, 50)
    @player.games.create!(cryptic: new_cryptic, status: :solved, started_at: started, solved_at: started + 20.minutes, points: 100)

    assert_equal Set[Date.new(2026, 12, 10)], @player.solved_days
  end

  # --- rebuild!: recalcula desde las partidas resueltas ---

  test "rebuild! cuenta tramos de días seguidos con algún críptico resuelto" do
    # Resolvió hace 6, 5 y 4 días (tramo de 3), y ayer y hoy (tramo de 2).
    travel_to Time.zone.local(2026, 12, 10, 15) do
      [ 6, 5, 4, 1, 0 ].each { |days_ago| solve(on: Date.current - days_ago) }
      solve(on: Date.current, twice: true) # dos el mismo día cuentan una vez

      StreakTracker.rebuild!(@player)
    end

    @player.reload
    assert_equal 2, @player.streak_days
    assert_equal 3, @player.best_streak_days
    assert_equal Date.new(2026, 12, 10), @player.last_played_on
  end

  test "rebuild! no cuenta las partidas rendidas ni las que siguen abiertas" do
    travel_to Time.zone.local(2026, 12, 10, 15) do
      solve(on: Date.current - 1)
      @player.games.create!(cryptic: new_cryptic, status: :surrendered, started_at: 1.hour.ago, points: 0)
      @player.games.create!(cryptic: new_cryptic, status: :in_progress, started_at: 1.minute.ago)

      StreakTracker.rebuild!(@player)
    end

    assert_equal 1, @player.reload.streak_days
    assert_equal Date.new(2026, 12, 9), @player.last_played_on
  end

  test "rebuild! sin partidas resueltas deja la racha en cero" do
    StreakTracker.rebuild!(@player)

    assert_equal [ 0, 0, nil ], [ @player.streak_days, @player.best_streak_days, @player.last_played_on ]
  end

  test "el día es el de Argentina: resolver a las 23:30 cuenta para ese día aunque en UTC ya sea el siguiente" do
    solve(at: Time.zone.local(2026, 12, 9, 23, 30))

    assert_equal Set[Date.new(2026, 12, 9)], @player.solved_days
  end

  private
    # Una copia válida del críptico MATE (una partida por críptico y por jugador).
    def new_cryptic
      cryptics(:mate).dup.tap do |cryptic|
        cryptic.source_id = "test-#{SecureRandom.hex(4)}"
        cryptic.save!
      end
    end

    def solve(on: nil, at: nil, twice: false)
      solved_at = at || on.in_time_zone.change(hour: 15)
      (twice ? 2 : 1).times do
        @player.games.create!(cryptic: new_cryptic, status: :solved, started_at: solved_at - 1.minute,
                              solved_at: solved_at, points: 100)
      end
    end
end
