require "test_helper"

class HowToPlayExampleTest < ActiveSupport::TestCase
  test "hay un ejemplo por cada tipo de juego de palabras" do
    assert_equal CrypticType.pluck(:key).sort, HowToPlayExample.all.map(&:type_key).sort
  end

  test "cada ejemplo pasa las mismas validaciones que un críptico del catálogo" do
    HowToPlayExample.all.each do |example|
      cryptic = example.to_cryptic

      assert cryptic.valid?, "#{example.type_key}: #{cryptic.errors.full_messages.to_sentence}"
    end
  end

  test "no muestra un ejemplo si su respuesta es la de un críptico activo" do
    visible = HowToPlayExample.visible([ "loro", "Salon" ]) # sin tilde y en minúsculas también cuenta

    assert_not_includes visible.map(&:answer), "LORO"
    assert_not_includes visible.map(&:answer), "SALÓN"
    assert_equal HowToPlayExample.all.size - 2, visible.size
  end

  test "por defecto compara con los crípticos activos de la base" do
    Cryptic.where(id: cryptics(:mate).id).update_all(answer: "PATO")

    assert_not_includes HowToPlayExample.visible.map(&:answer), "PATO"
  end

  test "un críptico inactivo con la misma respuesta no oculta el ejemplo" do
    Cryptic.where(id: cryptics(:mate).id).update_all(answer: "PATO", active: false)

    assert_includes HowToPlayExample.visible.map(&:answer), "PATO"
  end

  test "tampoco muestra un ejemplo si una de sus piezas es la respuesta de un críptico activo" do
    visible = HowToPlayExample.visible([ "Paso" ]) # pieza del contenedor PAYASO

    assert_not_includes visible.map(&:answer), "PAYASO"
    assert_equal HowToPlayExample.all.size - 1, visible.size
  end

  test "cada ejemplo declara sus piezas, aunque sea una lista vacía" do
    HowToPlayExample.all.each do |example|
      assert_kind_of Array, example.pieces, example.type_key
    end
  end
end
