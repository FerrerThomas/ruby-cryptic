require "test_helper"

class Admin::Cryptics::ActivationsControllerTest < ActionDispatch::IntegrationTest
  test "el admin desactiva un críptico y vuelve a la página de donde vino" do
    sign_in_as(users(:one))
    mate = cryptics(:mate)

    delete admin_cryptic_activation_path(mate), headers: { "HTTP_REFERER" => admin_cryptics_url(status: "active") }

    assert_redirected_to admin_cryptics_url(status: "active")
    assert_not mate.reload.active?
    assert_not mate.deactivated_by_sync?, "lo desactivó un admin, no la sincronización"
  end

  test "el admin activa un críptico" do
    sign_in_as(users(:one))
    camisa = cryptics(:camisa)

    post admin_cryptic_activation_path(camisa)

    assert_redirected_to admin_cryptic_path(camisa)
    assert camisa.reload.active?
  end

  test "activar a mano un críptico que desactivó la sincronización le saca la marca" do
    sign_in_as(users(:one))
    camisa = cryptics(:camisa)
    camisa.update_column(:deactivated_by_sync, true)

    post admin_cryptic_activation_path(camisa)

    assert camisa.reload.active?
    assert_not camisa.deactivated_by_sync?
  end

  test "el editor de puntajes no puede activar ni desactivar" do
    sign_in_as(users(:two))

    delete admin_cryptic_activation_path(cryptics(:mate))
    assert_redirected_to admin_root_path
    assert cryptics(:mate).reload.active?

    post admin_cryptic_activation_path(cryptics(:camisa))
    assert_redirected_to admin_root_path
    assert_not cryptics(:camisa).reload.active?
  end

  test "sin sesión no se puede" do
    delete admin_cryptic_activation_path(cryptics(:mate))

    assert_redirected_to new_session_path
    assert cryptics(:mate).reload.active?
  end
end
