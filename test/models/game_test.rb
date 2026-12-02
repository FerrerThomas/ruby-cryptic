require "test_helper"

class GameTest < ActiveSupport::TestCase
  setup do
    @player = Player.create!(name: "Tester") # sin partidas: puede tener una sin terminar
    @cryptic = cryptics(:camisa)
  end

  # --- Creación y estados ---

  test "una partida nueva queda pendiente, sin reloj, intentos, pistas ni puntos" do
    game = @player.games.create!(cryptic: @cryptic)

    assert game.pending?
    assert game.unfinished?
    assert_nil game.started_at
    assert_nil game.elapsed_seconds
    assert_equal 0, game.attempts_count
    assert_equal 0, game.hints_used
    assert_nil game.points
  end

  test "start! arranca el reloj y pasa a en curso" do
    game = @player.games.create!(cryptic: @cryptic)
    now = Time.current

    game.start!(now)

    assert game.in_progress?
    assert_equal now.to_i, game.started_at.to_i
  end

  test "start! no reinicia el reloj si ya había empezado" do
    game = @player.games.create!(cryptic: @cryptic)
    game.start!(10.minutes.ago)
    started = game.started_at

    game.start!

    assert_equal started, game.reload.started_at
  end

  test "el tiempo corre desde que apretó Jugar hasta que acertó" do
    game = games(:nandu_mate)

    assert_in_delta 40, game.elapsed_seconds, 1
  end

  test "el tiempo sigue corriendo mientras no termine" do
    game = @player.games.create!(cryptic: @cryptic)
    game.start!(2.minutes.ago)

    assert_in_delta 120, game.elapsed_seconds, 2
  end

  test "intentos y pistas que le quedan" do
    game = games(:nandu_mate)

    assert_equal 3, game.attempts_left
    assert_equal 3, game.hints_left
  end

  test "scopes de partidas sin terminar y terminadas" do
    assert_includes Game.unfinished, games(:pedrito_mate)
    assert_not_includes Game.unfinished, games(:nandu_mate)
    assert_includes Game.finished, games(:nandu_mate)
    assert_includes Game.finished, games(:nandu_camisa)
  end

  # --- Validaciones ---

  test "cada críptico se juega una sola vez por jugador" do
    game = Game.new(player: players(:pedrito), cryptic: cryptics(:mate))

    assert_not game.valid?
    assert game.errors.of_kind?(:cryptic_id, :taken)
  end

  test "otro jugador sí puede jugar el mismo críptico" do
    assert Game.new(player: players(:ofensivo), cryptic: cryptics(:mate)).valid?
  end

  test "no acepta un estado inventado" do
    game = Game.new(player: @player, cryptic: @cryptic, status: "ganada")

    assert_not game.valid?
    assert game.errors.of_kind?(:status, :inclusion)
  end

  test "hasta 5 intentos" do
    game = games(:nandu_mate)

    game.attempts_count = 5
    assert game.valid?

    game.attempts_count = 6
    assert_not game.valid?

    game.attempts_count = -1
    assert_not game.valid?
  end

  test "hasta 4 pistas" do
    game = games(:nandu_mate)

    game.hints_used = 4
    assert game.valid?

    game.hints_used = 5
    assert_not game.valid?
  end

  test "la pendiente no tiene inicio y las demás sí" do
    pending = games(:pedrito_mate)
    pending.started_at = Time.current
    assert_not pending.valid?

    in_progress = @player.games.build(cryptic: @cryptic, status: :in_progress)
    assert_not in_progress.valid?
    assert in_progress.errors.of_kind?(:started_at, :blank)
  end

  test "solo la resuelta tiene fecha de resolución, y no antes del inicio" do
    solved = games(:nandu_mate)
    solved.solved_at = nil
    assert_not solved.valid?

    solved.solved_at = solved.started_at - 1.second
    assert_not solved.valid?

    surrendered = games(:nandu_camisa)
    surrendered.solved_at = Time.current
    assert_not surrendered.valid?
  end

  test "los puntos dependen del estado" do
    open_game = games(:pedrito_mate)
    open_game.points = 50
    assert_not open_game.valid?, "una partida sin terminar no tiene puntos"

    solved = games(:nandu_mate)
    solved.points = nil
    assert_not solved.valid?
    solved.points = 9
    assert_not solved.valid?, "una resuelta da como mínimo 10"
    solved.points = 10
    assert solved.valid?

    surrendered = games(:nandu_camisa)
    surrendered.points = 5
    assert_not surrendered.valid?, "rendirse da 0"
  end

  # --- Restricciones en la base (aunque se saltee el modelo) ---

  test "la base no deja repetir jugador y críptico" do
    assert_raises(ActiveRecord::RecordNotUnique) do
      Game.new(player: players(:pedrito), cryptic: cryptics(:mate)).save!(validate: false)
    end
  end

  test "la base controla intentos, pistas, estado, fechas y puntos" do
    game = games(:nandu_mate)

    {
      attempts_count: 6,
      hints_used: 5,
      status: "ganada",
      solved_at: nil,
      points: 9
    }.each do |column, value|
      assert_raises(ActiveRecord::StatementInvalid, "#{column} = #{value.inspect}") do
        game.update_column(column, value)
      end
      game.reload
    end
  end

  test "la base no deja una pendiente con reloj ni una rendida con puntos" do
    assert_raises(ActiveRecord::StatementInvalid) do
      games(:pedrito_mate).update_column(:started_at, Time.current)
    end
    assert_raises(ActiveRecord::StatementInvalid) do
      games(:nandu_camisa).update_column(:points, 5)
    end
  end

  test "la base admite una sola partida sin terminar por jugador" do
    @player.games.create!(cryptic: cryptics(:mate))

    assert_raises(ActiveRecord::RecordNotUnique) do
      @player.games.create!(cryptic: @cryptic)
    end
  end

  test "la base no deja una partida en curso sin intentos" do
    game = @player.games.create!(cryptic: @cryptic)
    game.start!

    assert_raises(ActiveRecord::StatementInvalid) { game.update_column(:attempts_count, 5) }
  end

  test "start! deja guardado el críptico del día" do
    game = @player.games.create!(cryptic: cryptics(:mate))

    assert_difference "DailyCryptic.count", 1 do
      game.start!
    end
    assert_equal Date.current, DailyCryptic.last.date
  end

  # --- Asociaciones ---

  test "al borrar un jugador se borran sus partidas" do
    player = players(:nandu)

    assert_difference "Game.count", -2 do
      player.destroy
    end
  end

  test "no se puede borrar un críptico que ya se jugó" do
    cryptic = cryptics(:mate)

    assert_not cryptic.destroy
    assert cryptic.errors.any?
  end
end
