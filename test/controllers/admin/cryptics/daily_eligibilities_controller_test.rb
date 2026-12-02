require "test_helper"

class Admin::Cryptics::DailyEligibilitiesControllerTest < ActionDispatch::IntegrationTest
  test "el admin saca un críptico del críptico del día" do
    sign_in_as(users(:one))
    mate = cryptics(:mate)

    delete admin_cryptic_daily_eligibility_path(mate)

    assert_redirected_to admin_cryptic_path(mate)
    assert_not mate.reload.daily_eligible?
  end

  test "el admin lo vuelve a permitir" do
    sign_in_as(users(:one))
    mate = cryptics(:mate)
    mate.update!(daily_eligible: false)

    post admin_cryptic_daily_eligibility_path(mate)

    assert mate.reload.daily_eligible?
  end

  test "el detalle muestra si puede ser críptico del día y el botón" do
    sign_in_as(users(:one))

    get admin_cryptic_path(cryptics(:mate))

    assert_select "#daily-eligibility", /Puede ser críptico del día/
    assert_select "form[action=?]", admin_cryptic_daily_eligibility_path(cryptics(:mate))
  end

  test "el editor de puntajes no puede cambiarlo" do
    sign_in_as(users(:two))

    delete admin_cryptic_daily_eligibility_path(cryptics(:mate))

    assert_redirected_to admin_root_path
    assert cryptics(:mate).reload.daily_eligible?
  end
end
