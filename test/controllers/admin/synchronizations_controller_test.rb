require "test_helper"

# La API se simula con WebMock (ver test/services/cryptic_synchronizer_test.rb).
class Admin::SynchronizationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:one)
    @editor = users(:two)
    @url = Setting.current.cryptics_source_url
    Game.delete_all # las partidas de los fixtures apuntan a crípticos
    Cryptic.delete_all
  end

  def stub_catalog(file)
    stub_request(:get, @url).to_return(status: 200, body: file_fixture(file).read,
                                       headers: { "Content-Type" => "application/json" })
  end

  # --- Permisos: solo admins ---

  test "sin sesión redirige al login" do
    get admin_synchronizations_path

    assert_redirected_to new_session_path
  end

  test "el editor de puntajes no puede ver ni sincronizar aunque escriba la URL a mano" do
    sync = Synchronization.create!(status: :unchanged, source_url: @url, version: "v1")
    sign_in_as(@editor)

    get admin_synchronizations_path
    assert_redirected_to admin_root_path

    get admin_synchronization_path(sync)
    assert_redirected_to admin_root_path

    assert_no_difference -> { Synchronization.count } do
      post admin_synchronizations_path
    end
    assert_redirected_to admin_root_path
    assert_not_requested :get, @url
  end

  test "el menú muestra Sincronización al admin y no al editor" do
    sign_in_as(@admin)
    get admin_root_path
    assert_select "nav a[href=?]", admin_synchronizations_path

    sign_out
    sign_in_as(@editor)
    get admin_root_path
    assert_select "nav a[href=?]", admin_synchronizations_path, count: 0
  end

  # --- Botón «Sincronizar ahora» + informe ---

  test "sincronizar ahora llama al servicio, registra al admin y muestra el informe" do
    stub_catalog("cryptics.json")
    sign_in_as(@admin)

    assert_difference -> { Synchronization.count }, 1 do
      post admin_synchronizations_path
    end

    sync = Synchronization.last
    assert_equal @admin, sync.user
    assert_redirected_to admin_synchronization_path(sync)

    follow_redirect!
    assert_select ".alert-success", "Sincronización terminada."
    assert_select ".display-6", "42" # creados
    assert_equal 42, Cryptic.active.count
  end

  test "el informe muestra cada rechazado con su id y su motivo" do
    stub_catalog("cryptics_with_errors.json")
    sign_in_as(@admin)

    post admin_synchronizations_path
    follow_redirect!

    assert_select "h2", "Rechazados"
    assert_select "tbody tr", 6
    assert_select "td", "cr-105"
    assert_select "td", /«palindromo» no es un valor válido/
  end

  test "si falla muestra el error y que no se modificó nada" do
    stub_request(:get, @url).to_timeout
    sign_in_as(@admin)

    post admin_synchronizations_path

    assert Synchronization.last.failed?
    follow_redirect!
    assert_select ".alert-danger", /La sincronización falló/
    assert_select ".alert-danger", /No se pudo conectar con la fuente/
  end

  test "si la versión es la misma informa sin cambios" do
    stub_catalog("cryptics.json")
    sign_in_as(@admin)
    post admin_synchronizations_path

    post admin_synchronizations_path
    follow_redirect!

    assert_select "p.lead", /Sin cambios/
  end

  # --- Historial ---

  test "el historial lista todas las sincronizaciones, la más reciente primero" do
    old = Synchronization.create!(status: :failed, source_url: @url, error_message: "Timeout", created_at: 2.days.ago)
    recent = Synchronization.create!(status: :success, source_url: @url, version: "v2", created_count: 3, user: @admin)
    sign_in_as(@admin)

    get admin_synchronizations_path

    assert_response :success
    assert_select "tbody tr", 2
    assert_select "tbody tr:first-child[id=?]", "synchronization_#{recent.id}"
    assert_select "tbody tr:last-child[id=?]", "synchronization_#{old.id}"
    assert_select "td", @admin.email_address
    assert_select "td", "No se modificó nada"
  end

  test "el historial vacío lo avisa" do
    sign_in_as(@admin)

    get admin_synchronizations_path

    assert_select ".alert", /Todavía no se sincronizó nunca/
  end
end
