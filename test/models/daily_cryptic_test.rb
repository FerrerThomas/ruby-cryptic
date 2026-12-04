require "test_helper"

class DailyCrypticTest < ActiveSupport::TestCase
  setup do
    @mate = cryptics(:mate)
    @camisa = cryptics(:camisa)
    @camisa.update!(active: true) # dos candidatos: MATE y CAMISA
  end

  # --- Determinístico a partir de la fecha ---

  test "la misma fecha da siempre el mismo críptico" do
    date = Date.new(2026, 12, 25)

    assert_equal DailyCryptic.preview(date), DailyCryptic.preview(date)
    assert_includes [ @mate, @camisa ], DailyCryptic.preview(date)
  end

  test "la posición sale del hash de la fecha" do
    date = Date.new(2026, 12, 25)
    expected = Digest::SHA256.hexdigest("2026-12-25").to_i(16) % 2

    assert_equal expected, DailyCryptic.index_for(date, 2)
    assert_equal [ @mate, @camisa ].sort_by(&:source_id)[expected], DailyCryptic.preview(date)
  end

  test "con varios días salen crípticos distintos, no siempre el mismo" do
    picks = (0...30).map { |days| DailyCryptic.preview(Date.new(2026, 12, 1) + days) }

    assert_equal [ @camisa, @mate ].to_set, picks.to_set
  end

  test "solo elige entre los activos que pueden ser críptico del día" do
    @camisa.update!(daily_eligible: false)
    assert_equal [ @mate ], (0...10).map { |days| DailyCryptic.preview(Date.current + days) }.uniq

    @mate.deactivate!
    assert_nil DailyCryptic.preview(Date.current), "no hay ninguno elegible"
    assert_nil DailyCryptic.today
  end

  # --- El de hoy queda fijo ---

  test "el de hoy se guarda la primera vez y después no se vuelve a crear" do
    assert_difference -> { DailyCryptic.count }, 1 do
      first = DailyCryptic.today
      assert_equal first, DailyCryptic.today
    end
    assert_equal Date.current, DailyCryptic.last.date
  end

  test "el de hoy no cambia aunque cambie el catálogo en el medio del día" do
    chosen = DailyCryptic.today
    chosen.update!(daily_eligible: false) # con el catálogo nuevo, pick daría el otro

    assert_equal chosen, DailyCryptic.today
  end

  test "si un admin desactiva el críptico de hoy, se elige otro" do
    chosen = DailyCryptic.today
    chosen.deactivate!

    replacement = DailyCryptic.today

    assert_not_equal chosen, replacement
    assert replacement.active?
    assert_equal 1, DailyCryptic.where(date: Date.current).count
  end

  test "no puede haber dos para la misma fecha (modelo y base)" do
    DailyCryptic.create!(date: Date.current, cryptic: @mate)

    assert_not DailyCryptic.new(date: Date.current, cryptic: @camisa).valid?
    assert_raises(ActiveRecord::RecordNotUnique) do
      DailyCryptic.new(date: Date.current, cryptic: @camisa).save(validate: false)
    end
  end

  # --- ¿Vale el doble? ---

  test "daily? dice si un críptico es el de hoy" do
    today = DailyCryptic.today
    other = ([ @mate, @camisa ] - [ today ]).first

    assert DailyCryptic.daily?(today)
    assert_not DailyCryptic.daily?(other)
    assert_not DailyCryptic.daily?(nil)
  end

  test "daily? de una fecha pasada mira lo que quedó guardado" do
    DailyCryptic.create!(date: Date.yesterday, cryptic: @camisa)

    assert DailyCryptic.daily?(@camisa, Date.yesterday)
    assert_not DailyCryptic.daily?(@mate, Date.yesterday)
  end

  test "una partida empezada hoy con el críptico del día vale el doble" do
    today = DailyCryptic.today
    game = Game.new(player: players(:ofensivo), cryptic: today, status: :in_progress, started_at: Time.current)

    assert game.daily?
  end

  test "daily? de una partida: el día en que la empezó, o hoy si todavía no empezó" do
    today = DailyCryptic.today
    other = ([ @mate, @camisa ] - [ today ]).first

    assert Game.new(cryptic: today, status: :pending).daily?, "sin empezar: si lo empieza hoy, vale el doble"
    assert_not Game.new(cryptic: other, status: :in_progress, started_at: Time.current).daily?
    assert_not Game.new(cryptic: today, status: :in_progress, started_at: 2.days.ago).daily?, "lo empezó otro día"
  end
end
