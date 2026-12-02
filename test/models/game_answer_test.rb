require "test_helper"

# Validar respuestas en el servidor (#13): Game#submit_answer!.
class GameAnswerTest < ActiveSupport::TestCase
  setup do
    travel_to Time.zone.local(2026, 12, 10, 15)
    @player = players(:pedrito)
    @game = games(:pedrito_mate) # MATE: oculta (100) × fácil (×1), referencia 60 s
    @game.start!(30.seconds.ago)
  end

  # --- Normalización ---

  test "acepta la respuesta sin tildes, mayúsculas, espacios ni signos" do
    [ "mate", "Maté", " M A T E ", "¡MATE!" ].each do |guess|
      @game.update_columns(status: "in_progress", solved_at: nil, points: nil, attempts_count: 0)

      assert_equal :solved, @game.submit_answer!(guess), guess.inspect
    end
  end

  test "la Ñ no es una N" do
    cryptic = cryptics(:mate)
    cryptic.update_column(:answer, "AÑO")

    assert_equal :wrong, @game.submit_answer!("ano")
    assert_equal :solved, @game.submit_answer!("año")
  end

  # --- Acertar ---

  test "al acertar guarda la hora, el intento y los puntos" do
    assert_equal :solved, @game.submit_answer!("Mate")

    @game.reload
    assert @game.solved?
    assert_equal Time.current, @game.solved_at
    assert_equal 1, @game.attempts_count
    assert_in_delta 30, @game.elapsed_seconds, 1
  end

  test "los puntos salen del ScoreCalculator con tiempo, pistas, racha y críptico del día" do
    # MATE es el único elegible, así que hoy es el críptico del día: vale el doble.
    # 100 × 1 (a tiempo) × 1 (sin pistas) × 1,05 (primer día de racha) × 2 = 210
    @game.submit_answer!("mate")
    assert_equal 210, @game.reload.points
  end

  test "si no es el críptico del día, no se duplica" do
    not_daily!

    # 100 × 1 × 1 × 1,05 = 105
    @game.submit_answer!("mate")
    assert_equal 105, @game.reload.points
  end

  test "las pistas y el tiempo restan puntos" do
    not_daily!
    @game.update_columns(started_at: 120.seconds.ago, hints_used: 1)

    # 100 × (60 ÷ 120 = 0,5) × (1 − 0,2 = 0,8) × 1,05 = 42
    @game.submit_answer!("mate")
    assert_equal 42, @game.reload.points
  end

  test "al acertar actualiza la racha del jugador" do
    assert_equal 0, @player.streak_days

    @game.submit_answer!("mate")

    @player.reload
    assert_equal 1, @player.streak_days
    assert_equal Date.current, @player.last_played_on
  end

  # --- Errar ---

  test "una respuesta incorrecta gasta un intento y la partida sigue" do
    assert_equal :wrong, @game.submit_answer!("cama")

    @game.reload
    assert @game.in_progress?
    assert_equal 1, @game.attempts_count
    assert_equal 4, @game.attempts_left
    assert_nil @game.points
  end

  test "al errar el quinto intento la partida termina con 0 puntos" do
    4.times { assert_equal :wrong, @game.submit_answer!("cama") }
    assert_equal :out_of_attempts, @game.submit_answer!("cama")

    @game.reload
    assert @game.surrendered?
    assert @game.out_of_attempts?
    assert_equal 0, @game.points
    assert_equal 5, @game.attempts_count
  end

  test "acertar en el quinto intento vale" do
    4.times { @game.submit_answer!("cama") }

    assert_equal :solved, @game.submit_answer!("mate")
    assert_equal 5, @game.reload.attempts_count
  end

  test "errar no toca la racha" do
    @game.submit_answer!("cama")

    assert_equal 0, @player.reload.streak_days
  end

  test "rendirse con el botón no es quedarse sin intentos" do
    @game.update!(status: :surrendered, points: 0, attempts_count: 2)

    assert_not @game.out_of_attempts?
  end

  # --- Casos que no gastan intento ---

  test "una respuesta sin letras no gasta un intento" do
    [ "", "   ", "¿?!" ].each do |guess|
      assert_equal :blank, @game.submit_answer!(guess)
    end
    assert_equal 0, @game.reload.attempts_count
  end

  test "no se puede responder una partida sin empezar ni una terminada" do
    pending = Player.create!(name: "Otro").games.create!(cryptic: cryptics(:camisa))
    assert_equal :not_playing, pending.submit_answer!("camisa")
    assert_equal 0, pending.reload.attempts_count

    @game.submit_answer!("mate")
    assert_equal :not_playing, @game.submit_answer!("mate")
    assert_equal 1, @game.reload.attempts_count
  end

  private
    # start! (en el setup) ya guardó a MATE como críptico del día: para probar una
    # partida común hay que sacarlo de la lista y borrar el registro de hoy.
    def not_daily!
      cryptics(:mate).update_column(:daily_eligible, false)
      DailyCryptic.delete_all
    end
end
