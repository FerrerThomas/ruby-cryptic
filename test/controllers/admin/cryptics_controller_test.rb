require "test_helper"

class Admin::CrypticsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:one)
    @editor = users(:two)
  end

  # --- Permisos: solo admins ---

  test "sin sesión redirige al login" do
    get admin_cryptics_path

    assert_redirected_to new_session_path
  end

  test "el editor de puntajes no puede entrar aunque escriba la URL a mano" do
    sign_in_as(@editor)

    get admin_cryptics_path
    assert_redirected_to admin_root_path

    get admin_cryptic_path(cryptics(:mate))
    assert_redirected_to admin_root_path
  end

  test "el menú muestra Crípticos al admin y no al editor" do
    sign_in_as(@admin)
    get admin_root_path
    assert_select "nav a[href=?]", admin_cryptics_path

    sign_out
    sign_in_as(@editor)
    get admin_root_path
    assert_select "nav a[href=?]", admin_cryptics_path, count: 0
  end

  # --- Listado ---

  test "lista todos los crípticos, activos e inactivos" do
    sign_in_as(@admin)

    get admin_cryptics_path

    assert_response :success
    assert_select "tbody tr", 2
    assert_select "tr##{dom_id(cryptics(:mate))}"
    assert_select "tr##{dom_id(cryptics(:camisa))}"
  end

  test "filtra por estado" do
    sign_in_as(@admin)

    get admin_cryptics_path(status: "inactive")

    assert_select "tbody tr", 1
    assert_select "tr##{dom_id(cryptics(:camisa))}"
  end

  test "filtra por dificultad y tipo" do
    sign_in_as(@admin)

    get admin_cryptics_path(difficulty_id: difficulties(:facil).id, cryptic_type_id: cryptic_types(:oculta).id)

    assert_select "tbody tr", 1
    assert_select "tr##{dom_id(cryptics(:mate))}"
  end

  test "filtra por origen" do
    cryptics(:camisa).update_column(:origin, "Otra fuente")
    sign_in_as(@admin)

    get admin_cryptics_path(origin: "Otra fuente")

    assert_select "tbody tr", 1
    assert_select "tr##{dom_id(cryptics(:camisa))}"
  end

  test "si ninguno coincide lo avisa" do
    sign_in_as(@admin)

    get admin_cryptics_path(origin: "No existe")

    assert_select "tbody tr", 0
    assert_select ".alert", /No hay crípticos con esos filtros/
  end

  # --- Detalle ---

  test "muestra el detalle con la solución" do
    sign_in_as(@admin)

    get admin_cryptic_path(cryptics(:camisa))

    assert_response :success
    assert_select "h1", /Mi metido en el hogar da una prenda/
    assert_select "dd", "CAMISA"
  end

  # --- Estadísticas (fixtures: MATE resuelto por Ñandú en 40 s; CAMISA, Ñandú se rindió) ---

  test "el listado muestra las estadísticas de cada críptico" do
    sign_in_as(@admin)

    get admin_cryptics_path

    assert_select "tr##{dom_id(cryptics(:mate))}" do
      assert_select "td", "1"     # jugado
      assert_select "td", "100 %" # resuelto
      assert_select "td", "40 s"  # tiempo promedio
    end
    assert_select "tr##{dom_id(cryptics(:camisa))}" do
      assert_select "td", "0 %"
      assert_select "td", "—"
    end
  end

  test "el detalle muestra las estadísticas" do
    sign_in_as(@admin)

    get admin_cryptic_path(cryptics(:mate))

    assert_select "#stat-played", "1"
    assert_select "#stat-solved", "100 %"
    assert_select "#stat-time", "40 s"
  end

  test "un críptico que nadie jugó lo dice" do
    Game.delete_all
    sign_in_as(@admin)

    get admin_cryptic_path(cryptics(:mate))

    assert_select "#stat-played", "0"
    assert_select "#stat-solved", "—"
    assert_select "p", /Todavía nadie lo jugó/
  end
end
