require "test_helper"

# Página «Cómo se juega».
class InstructionsPageTest < ActionDispatch::IntegrationTest
  test "se ve sin haber elegido nombre y tiene todas las secciones" do
    get instructions_path

    assert_response :success
    %w[que-es partes paso-a-paso tipos partida pistas puntaje racha].each do |id|
      assert_select "section##{id} h2", 1
      assert_select ".howto-index a[href=?]", "##{id}"
    end
  end

  test "muestra un ejemplo por tipo, con la respuesta escondida hasta abrirla" do
    get instructions_path

    assert_select ".howto-type", HowToPlayExample.all.size
    assert_select ".howto-type details summary", text: "Ver la respuesta", count: HowToPlayExample.all.size
    assert_select "#tipo-doble-definicion .howto-type__clue", text: /Mensaje escrito o menú del restaurante/
    assert_select "#tipo-doble-definicion details", text: /CARTA/
  end

  test "marca la definición, el indicador y el material del ejemplo" do
    get instructions_path

    assert_select "#que-es mark.howto-mark--definicion", text: "un nacimiento"
    assert_select "#que-es mark.howto-mark--indicador", text: "revuelto"
    assert_select "#que-es mark.howto-mark--material", text: "Trapo"
  end

  test "si un ejemplo se parece a un críptico activo, se oculta el ejemplo pero no el tipo" do
    Cryptic.where(id: cryptics(:mate).id).update_all(answer: "LORO")

    get instructions_path

    assert_select "#tipo-oculta .howto-type__name", text: "Oculta"
    assert_select "#tipo-oculta .howto-type__unavailable"
    assert_no_match "Pinta el oro", response.body
  end

  test "si se oculta el ejemplo del paso a paso, la sección sigue con los pasos en general" do
    Cryptic.where(id: cryptics(:mate).id).update_all(answer: "PAYASO")

    get instructions_path

    assert_select "section#paso-a-paso ol li", 5
    assert_select ".howto-index a[href=?]", "#paso-a-paso"
    assert_no_match "tranco", response.body
  end

  test "la regla de comparar respuestas se muestra con la de un ejemplo visible" do
    get instructions_path

    assert_select "#partida", text: /«salon», «Salón» y « SALÓN » son lo mismo/
    assert_select "#partida", text: /«pezuna» no es «pezuña»/
  end

  test "si la respuesta de ese ejemplo es la de un críptico activo, la regla usa otra" do
    Cryptic.where(id: cryptics(:mate).id).update_all(answer: "SALÓN")
    Cryptic.where(id: cryptics(:camisa).id).update_all(answer: "PEZUÑA", active: true) # en los fixtures está inactivo

    get instructions_path

    words = css_select("#partida").text.scan(/[[:alpha:]]+/).map { |word| TextNormalizer.letters(word) }
    assert_not_includes words, "salon"
    assert_not_includes words, "pezuña"
  end

  test "los valores del puntaje salen de la configuración actual" do
    cryptic_types(:anagrama).update!(points: 250)
    difficulties(:medio).update!(multiplier: 2.5)

    get instructions_path

    assert_select ".howto-points li", text: /Anagrama\s+250 puntos/
    assert_select ".howto-table td", text: "×2,5"
  end

  test "el ejemplo de puntaje da lo mismo que el del enunciado con los valores iniciales" do
    get instructions_path

    assert_select ".howto-formula strong", text: "144 puntos"
  end

  test "las tablas de pistas y de racha usan los factores del puntaje" do
    get instructions_path

    assert_select "#pistas .howto-table td", text: "0,80"
    assert_select "#pistas .howto-table td", text: "0,20"
    assert_select "#puntaje .howto-table td", text: "10 o más"
    assert_select "#puntaje .howto-table td", text: "1,50"
  end
end
