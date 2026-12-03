require "test_helper"

# Pistas escalonadas (#14): Game#take_hint!, #hint_revealed? y #next_hint.
class GameHintTest < ActiveSupport::TestCase
  setup do
    travel_to Time.zone.local(2026, 12, 10, 15)
    @game = games(:pedrito_mate)
    @game.start!(30.seconds.ago)
  end

  test "las pistas salen en orden: tipo, definición, indicador y material, ayuda" do
    assert_equal :type, @game.next_hint

    %i[ definition wordplay help ].each do |expected|
      assert_equal :taken, @game.take_hint!
      assert_equal expected, @game.next_hint
    end

    assert_equal :taken, @game.take_hint!
    assert_nil @game.next_hint
    assert_equal 4, @game.reload.hints_used
  end

  test "hasta cuatro pistas" do
    4.times { @game.take_hint! }

    assert_equal :no_more, @game.take_hint!
    assert_equal 4, @game.reload.hints_used
  end

  test "solo ve las pistas que pidió" do
    @game.take_hint!
    @game.take_hint!

    assert @game.hint_revealed?(:type)
    assert @game.hint_revealed?(:definition)
    assert_not @game.hint_revealed?(:wordplay)
    assert_not @game.hint_revealed?(:help)
  end

  test "terminada la partida se ven todas" do
    @game.surrender!

    assert Game::HINTS.all? { |hint| @game.hint_revealed?(hint) }
  end

  test "no se piden pistas sin apretar Jugar ni con la partida terminada" do
    pending = Player.create!(name: "Otro").games.create!(cryptic: cryptics(:mate))
    assert_equal :not_playing, pending.take_hint!
    assert_equal 0, pending.reload.hints_used

    @game.submit_answer!("mate")
    assert_equal :not_playing, @game.take_hint!
    assert_equal 0, @game.reload.hints_used
  end

  test "cada pista resta el 20 % de los puntos al acertar" do
    cryptics(:mate).update_column(:daily_eligible, false)
    DailyCryptic.delete_all # start! (en el setup) ya había guardado a MATE como el del día
    2.times { @game.take_hint! }

    @game.submit_answer!("mate")

    # 100 × 1 (a tiempo) × (1 − 0,2 × 2 = 0,6) × 1,05 (primer día de racha) = 63
    assert_equal 63, @game.reload.points
  end
end
