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

  test "una partida sin terminar no se comparte" do
    assert_nil daily_share_text(game(status: :in_progress), url: URL)
  end

  test "el link de WhatsApp lleva el texto codificado para URL" do
    url = whatsapp_share_url("Hola mundo\n✅")

    assert_equal "https://wa.me/?text=Hola%20mundo%0A%E2%9C%85", url
  end
end
