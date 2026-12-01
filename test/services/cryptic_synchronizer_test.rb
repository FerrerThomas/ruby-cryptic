require "test_helper"

# Los pedidos HTTP se simulan con WebMock: los tests no salen a internet.
# test/fixtures/files tiene una copia de los dos catálogos de la cátedra.
class CrypticSynchronizerTest < ActiveSupport::TestCase
  URL = Setting::DEFAULT_CRYPTICS_SOURCE_URL

  setup do
    Game.delete_all # las partidas de los fixtures apuntan a crípticos
    Cryptic.delete_all # base vacía, como en el primer db:seed
  end

  def catalog(file = "cryptics.json")
    JSON.parse(file_fixture(file).read)
  end

  def stub_catalog(data)
    stub_request(:get, URL).to_return(status: 200, body: data.to_json,
                                      headers: { "Content-Type" => "application/json" })
  end

  def synchronize
    CrypticSynchronizer.call(user: users(:one), url: URL)
  end

  # Una nueva publicación del catálogo: otra versión, con los cambios que haga el bloque.
  def new_version_of_catalog
    catalog.merge("version" => "2026-12-01.1").tap { |data| yield data }
  end

  def find_in(data, id)
    data["cripticos"].find { |item| item["id"] == id }
  end

  # --- 3. Crear y actualizar ---

  test "la primera sincronización crea todos los crípticos del catálogo" do
    stub_catalog(catalog)

    sync = synchronize

    assert sync.success?
    assert_equal 42, sync.created_count
    assert_equal 0, sync.rejected_count
    assert_equal 42, Cryptic.active.count
    assert_equal "2026-11-17.1", sync.version
    assert_equal users(:one), sync.user

    camisa = Cryptic.find_by!(source_id: "cr-013")
    assert_equal [ "Mi", "el hogar" ], camisa.material
    assert_equal "contenedor", camisa.cryptic_type.key
    assert_equal "medio", camisa.difficulty.key
    assert_equal "TTPS Opcion Ruby", camisa.origin
  end

  test "actualiza solo los que cambiaron" do
    stub_catalog(catalog)
    synchronize

    stub_catalog(new_version_of_catalog { |data| find_in(data, "cr-001")["ayuda"] = "Mirá bien las dos primeras palabras." })
    sync = synchronize

    assert_equal [ 0, 1, 0 ], [ sync.created_count, sync.updated_count, sync.deactivated_count ]
    assert_equal "Mirá bien las dos primeras palabras.", Cryptic.find_by!(source_id: "cr-001").help_text
  end

  test "crea los nuevos de una versión posterior" do
    stub_catalog(new_version_of_catalog { |data| data["cripticos"].pop })
    synchronize

    stub_catalog(new_version_of_catalog { |data| data["version"] = "2026-12-02.1" })
    sync = synchronize

    assert_equal 1, sync.created_count
    assert Cryptic.exists?(source_id: "cr-042")
  end

  # --- 2. Sin cambios ---

  test "si la versión es la misma de la última exitosa informa sin cambios y no toca nada" do
    stub_catalog(catalog)
    synchronize

    changed = catalog.tap { |data| find_in(data, "cr-001")["ayuda"] = "Otra ayuda" } # misma versión
    stub_catalog(changed)
    sync = synchronize

    assert sync.unchanged?
    assert_equal "Sin cambios: la versión 2026-11-17.1 ya estaba sincronizada.", sync.summary
    assert_not_equal "Otra ayuda", Cryptic.find_by!(source_id: "cr-001").help_text
  end

  # --- 5. Desactivar los que ya no vienen ---

  test "desactiva los que ya no vienen en la fuente, sin borrarlos" do
    stub_catalog(catalog)
    synchronize

    stub_catalog(new_version_of_catalog { |data| data["cripticos"].reject! { |item| item["id"] == "cr-042" } })
    sync = synchronize

    assert_equal 1, sync.deactivated_count
    assert_equal 42, Cryptic.count
    assert_not Cryptic.find_by!(source_id: "cr-042").active?
  end

  test "reactiva los que desactivó la sincronización cuando vuelven a la fuente" do
    stub_catalog(catalog)
    synchronize

    # Se sincroniza otro catálogo (el de errores): los 42 desaparecen y se desactivan.
    stub_catalog(catalog("cryptics_with_errors.json"))
    assert_equal 42, synchronize.deactivated_count

    # Se vuelve a la fuente original (otra versión): vuelven todos.
    stub_catalog(new_version_of_catalog { })
    sync = synchronize

    assert_equal 42, sync.updated_count
    assert_equal 42, Cryptic.where(source_id: catalog["cripticos"].map { |c| c["id"] }).active.count
    assert_not Cryptic.exists?(deactivated_by_sync: true, active: true)
  end

  test "no reactiva un críptico que un admin desactivó a mano" do
    stub_catalog(catalog)
    synchronize
    Cryptic.find_by!(source_id: "cr-001").update!(active: false)

    stub_catalog(new_version_of_catalog { |data| find_in(data, "cr-001")["ayuda"] = "Nueva ayuda" })
    synchronize

    cryptic = Cryptic.find_by!(source_id: "cr-001")
    assert_equal "Nueva ayuda", cryptic.help_text
    assert_not cryptic.active?
  end

  # --- 4. Inválidos: se saltean y se informan ---

  test "el catálogo con errores rechaza los inválidos con id y motivo, y procesa los demás" do
    stub_catalog(catalog("cryptics_with_errors.json"))

    sync = synchronize

    assert sync.success?
    assert_equal 1, sync.created_count # el primer cr-101 (MORA)
    assert_equal 6, sync.rejected_count
    assert_equal %w[cr-101 cr-102 cr-103 cr-104 cr-105 cr-107], sync.rejections.map { |r| r["id"] }.sort

    reasons = sync.rejections.to_h { |r| [ r["id"], r["reason"] ] }
    assert_match "repetido", reasons["cr-101"]
    assert_match "dice 6 letras pero la respuesta tiene 5", reasons["cr-102"]
    assert_match "mismas letras", reasons["cr-103"]
    assert_match "Respuesta", reasons["cr-104"]
    assert_match "«palindromo» no es un valor válido", reasons["cr-105"]
    assert_match "«experto» no es un valor válido", reasons["cr-105"]
    assert_match "«una planta» no aparece en el enunciado", reasons["cr-107"]
  end

  test "un críptico que llega inválido conserva su versión anterior" do
    stub_catalog(catalog)
    synchronize

    stub_catalog(new_version_of_catalog { |data| find_in(data, "cr-001")["respuesta"] = "TOMATE" })
    sync = synchronize

    assert_equal [ "cr-001" ], sync.rejections.map { |r| r["id"] }
    assert_equal "MATE", Cryptic.find_by!(source_id: "cr-001").answer
    assert Cryptic.find_by!(source_id: "cr-001").active?, "sigue en la fuente: no se desactiva"
  end

  # --- 1. Errores de red y de JSON: no se toca nada ---

  def assert_fails_without_touching_anything(message_fragment)
    stub_catalog(catalog)
    synchronize
    before = Cryptic.order(:id).pluck(:source_id, :active, :updated_at)

    yield
    sync = synchronize

    assert sync.failed?
    assert_match message_fragment, sync.error_message
    assert_equal before, Cryptic.order(:id).pluck(:source_id, :active, :updated_at)
  end

  test "timeout: falla y no toca nada" do
    assert_fails_without_touching_anything("No se pudo conectar") do
      stub_request(:get, URL).to_timeout
    end
  end

  test "conexión rechazada: falla y no toca nada" do
    assert_fails_without_touching_anything("No se pudo conectar") do
      stub_request(:get, URL).to_raise(Errno::ECONNREFUSED)
    end
  end

  test "la fuente responde con error HTTP: falla y no toca nada" do
    assert_fails_without_touching_anything("HTTP 404") do
      stub_request(:get, URL).to_return(status: 404, body: "Not Found")
    end
  end

  test "la respuesta no es JSON: falla y no toca nada" do
    assert_fails_without_touching_anything("no es un JSON válido") do
      stub_request(:get, URL).to_return(status: 200, body: "<html>¡Hola!</html>")
    end
  end

  test "un JSON sin el formato del catálogo: falla y no toca nada" do
    assert_fails_without_touching_anything("no tiene el formato del catálogo") do
      stub_catalog({ "hola" => "mundo" })
    end
  end

  test "un catálogo vacío: falla y no desactiva todo" do
    assert_fails_without_touching_anything("no trae ningún críptico") do
      stub_catalog(catalog.merge("version" => "vacia", "cripticos" => []))
    end
  end

  test "una URL que no es http: falla sin hacer el pedido" do
    sync = CrypticSynchronizer.call(url: "ftp://ejemplo.com/cryptics.json")

    assert sync.failed?
    assert_match "http:// o https://", sync.error_message
  end

  test "una sincronización fallida no cuenta como la última exitosa" do
    stub_request(:get, URL).to_timeout
    synchronize

    stub_catalog(catalog)
    assert synchronize.success?
  end

  # --- 6. Registro ---

  test "cada sincronización queda registrada, también las fallidas y sin cambios" do
    stub_catalog(catalog)

    assert_difference -> { Synchronization.count }, 2 do
      synchronize # exitosa
      synchronize # sin cambios
    end

    stub_request(:get, URL).to_timeout
    assert_difference -> { Synchronization.failed.count }, 1 do
      synchronize
    end
  end

  test "desde los seeds o la consola se puede sincronizar sin admin y con la URL configurada" do
    stub_catalog(catalog)

    sync = CrypticSynchronizer.call

    assert sync.success?
    assert_nil sync.user
    assert_equal Setting.current.cryptics_source_url, sync.source_url
  end
end
