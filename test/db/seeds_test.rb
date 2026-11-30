require "test_helper"

# Corre db/seeds.rb tal cual lo corre `bin/rails db:setup`, con la API simulada por WebMock.
class SeedsTest < ActiveSupport::TestCase
  setup do
    Cryptic.delete_all # base sin crípticos, como recién creada
    @catalog = file_fixture("cryptics.json").read
  end

  def stub_source
    stub_request(:get, Setting.current.cryptics_source_url)
      .to_return(status: 200, body: @catalog, headers: { "Content-Type" => "application/json" })
  end

  # Devuelve lo que imprimió (stdout + stderr) para poder revisarlo.
  def load_seeds
    out, err = capture_io { Rails.application.load_seed }
    out + err
  end

  test "deja el sistema listo para jugar: admin, configuración y catálogo sincronizado" do
    stub_source

    output = load_seeds

    assert User.find_by!(email_address: "admin@rubipticos.test").admin?
    assert User.find_by!(email_address: "editor@rubipticos.test").score_editor?
    assert_equal 13, CrypticType.count
    assert_equal 3, Difficulty.count
    assert Setting.exists?

    assert_equal 42, Cryptic.active.count
    sync = Synchronization.last
    assert sync.success?
    assert_nil sync.user, "la hizo el sistema, no un admin"
    assert_match "42 creados", output
  end

  test "es idempotente: correrlo dos veces no duplica nada" do
    stub_source
    load_seeds

    assert_no_difference [ "User.count", "CrypticType.count", "Difficulty.count", "Cryptic.count" ] do
      load_seeds
    end
    assert Synchronization.last.unchanged?
  end

  test "sin conexión no corta el setup: carga lo demás y avisa" do
    stub_request(:get, Setting.current.cryptics_source_url).to_timeout

    output = assert_nothing_raised { load_seeds }

    assert User.exists?(email_address: "admin@rubipticos.test")
    assert_equal 0, Cryptic.count
    assert Synchronization.last.failed?
    assert_match "No se pudo cargar el catálogo", output
  end
end
