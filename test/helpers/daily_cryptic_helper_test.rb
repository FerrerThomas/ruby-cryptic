require "test_helper"

class DailyCrypticHelperTest < ActionView::TestCase
  URL = "https://rubipticos.test/"

  setup do
    @started = Time.zone.local(2026, 12, 2, 10, 0, 0)
  end

  def game(**attrs)
    Game.new(cryptic: cryptics(:mate), started_at: @started, **attrs)
  end

  test "resuelto: tiempo, intentos, pistas y puntos, sin revelar la respuesta" do
    text = daily_share_text(game(status: :solved, solved_at: @started + 84, attempts_count: 3, hints_used: 1, points: 288), url: URL)

    assert_equal <<~TEXT.chomp, text
      Rubípticos · Críptico del día 02/12/2026
      «La cama tejida esconde la infusión argentina (4)»
      ✅ Resuelto en 1 min 24 s
      Intentos: ❌❌✅
      Pistas: 💡
      +288 puntos
      ¿Te animás? https://rubipticos.test/
    TEXT
    assert_no_match(/MATE/, text)
  end

  test "rendido: lo dice y no muestra puntos" do
    text = daily_share_text(game(status: :surrendered, attempts_count: 3, hints_used: 0, points: 0), url: URL)

    assert_match "🏳️ Me rendí después de 3 intentos", text
    assert_match "Sin pistas", text
    assert_no_match(/puntos/, text)
    assert_no_match(/MATE/, text)
  end

  test "sin intentos: lo dice en vez de «me rendí»" do
    text = daily_share_text(game(status: :surrendered, attempts_count: 5, hints_used: 0, points: 0), url: URL)

    assert_match "❌❌❌❌❌ Sin intentos", text
    assert_no_match(/Me rendí/, text)
    assert_no_match(/MATE/, text)
  end

  # --- Cualquier partida (#29) ---

  test "game_share_text: una partida común lleva la dificultad en el título" do
    cryptics(:mate).update_column(:daily_eligible, false) # que hoy no sea el del día

    text = game_share_text(game(status: :solved, solved_at: @started + 84, attempts_count: 1, hints_used: 0, points: 105), url: URL)

    assert_equal <<~TEXT.chomp, text
      Rubípticos · Críptico fácil
      «La cama tejida esconde la infusión argentina (4)»
      ✅ Resuelto en 1 min 24 s
      Intentos: ✅
      Sin pistas
      +105 puntos
      ¿Te animás? https://rubipticos.test/
    TEXT
    assert_no_match(/MATE/, text)
  end

  test "game_share_text: si era el críptico del día, lo dice" do
    DailyCryptic.create!(date: @started.to_date, cryptic: cryptics(:mate))

    text = game_share_text(game(status: :surrendered, attempts_count: 2, hints_used: 1, points: 0), url: URL)

    assert_match "Rubípticos · Críptico del día 02/12/2026", text
    assert_match "🏳️ Me rendí después de 2 intentos", text
  end

  test "game_share_text: sin terminar no se comparte" do
    assert_nil game_share_text(game(status: :in_progress), url: URL)
  end

  test "una partida sin terminar no se comparte" do
    assert_nil daily_share_text(game(status: :in_progress), url: URL)
  end

  test "el link de WhatsApp lleva el texto codificado para URL" do
    url = whatsapp_share_url("Hola mundo\n✅")

    assert_equal "https://wa.me/?text=Hola%20mundo%0A%E2%9C%85", url
  end
end
