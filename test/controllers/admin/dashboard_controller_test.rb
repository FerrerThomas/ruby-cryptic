require "test_helper"

class Admin::DashboardControllerTest < ActionDispatch::IntegrationTest
  test "sin sesión redirige al login" do
    get admin_root_path

    assert_redirected_to new_session_path
  end

  test "con sesión muestra el panel" do
    sign_in_as(users(:one))

    get admin_root_path

    assert_response :success
    assert_select "h1", "Panel de administración"
  end

  # --- Críptico del día (#28) ---

  test "muestra el críptico del día y los próximos días" do
    sign_in_as(users(:one))

    get admin_root_path

    assert_select "#daily-cryptic", /La cama tejida esconde la infusión argentina/ # MATE, el único activo
    assert_select "#daily-upcoming li", 6
    assert_equal cryptics(:mate), DailyCryptic.find_by!(date: Date.current).cryptic
  end

  test "el editor de puntajes también lo ve, pero sin link al críptico" do
    sign_in_as(users(:two))

    get admin_root_path

    assert_select "#daily-cryptic", /La cama tejida/
    assert_select "#daily-cryptic a[href=?]", admin_cryptic_path(cryptics(:mate)), count: 0
  end

  test "sin crípticos elegibles lo avisa" do
    cryptics(:mate).update!(daily_eligible: false)
    sign_in_as(users(:one))

    get admin_root_path

    assert_select "#daily-cryptic .alert", /No hay ningún críptico activo/
  end
end
