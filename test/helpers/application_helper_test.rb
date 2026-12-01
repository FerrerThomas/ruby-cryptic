require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "enumeration_for cuenta las letras de cada palabra" do
    assert_equal "(2, 5)", enumeration_for("Mi racha")
    assert_equal "(5, 2, 10)", enumeration_for("Tabla de posiciones")
  end

  test "enumeration_for cuenta como el catálogo: la tilde no suma y la ñ es una letra" do
    assert_equal "(4, 2, 5)", enumeration_for("Cómo se juega")
    assert_equal "(5)", enumeration_for("Ñandú")
  end
end
