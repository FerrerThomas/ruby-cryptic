require "test_helper"

# Botón Rendirse (#15): Game#surrender!.
class GameSurrenderTest < ActiveSupport::TestCase
  setup do
    @player = players(:pedrito)
    @game = games(:pedrito_mate)
    @game.start!(1.minute.ago)
  end

  test "rendirse cierra la partida con 0 puntos" do
    assert @game.surrender!

    @game.reload
    assert @game.surrendered?
    assert @game.finished?
    assert_equal 0, @game.points
    assert_nil @game.solved_at
  end

  test "conserva los intentos que había usado y no cuenta como «sin intentos»" do
    2.times { @game.submit_answer!("cama") }

    @game.surrender!

    @game.reload
    assert_equal 2, @game.attempts_count
    assert_not @game.out_of_attempts?
  end

  test "rendirse no suma a la racha" do
    @game.surrender!

    @player.reload
    assert_equal 0, @player.streak_days
    assert_nil @player.last_played_on
  end

  test "no se puede rendir sin haber apretado Jugar" do
    pending = Player.create!(name: "Otro").games.create!(cryptic: cryptics(:mate))

    assert_not pending.surrender!
    assert pending.reload.pending?
  end

  test "una partida terminada no cambia" do
    @game.submit_answer!("mate")
    points = @game.reload.points

    assert_not @game.surrender!

    @game.reload
    assert @game.solved?
    assert_equal points, @game.points
  end

  test "después de rendirse ya no se puede responder" do
    @game.surrender!

    assert_equal :not_playing, @game.submit_answer!("mate")
    assert @game.reload.surrendered?
  end
end
