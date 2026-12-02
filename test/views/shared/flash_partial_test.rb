require "test_helper"

# Todavía ninguna acción pública usa flash (la primera será cambiar el nombre, #9):
# se prueba el parcial solo.
class FlashPartialTest < ActionView::TestCase
  test "muestra notice como aviso y alert como alerta" do
    flash[:notice] = "Listo."
    flash[:alert] = "Ojo."
    render partial: "shared/flash"

    assert_select ".alert-success[role=status]", text: "Listo."
    assert_select ".alert-danger[role=alert]", text: "Ojo."
  end

  test "cada mensaje tiene un botón para cerrarlo" do
    flash[:notice] = "Listo."
    flash[:alert] = "Ojo."
    render partial: "shared/flash"

    assert_select ".alert.alert-dismissible button.btn-close[data-bs-dismiss=alert][aria-label]", count: 2
  end

  test "sin flash no muestra nada" do
    render partial: "shared/flash"

    assert_select ".alert", count: 0
  end
end
