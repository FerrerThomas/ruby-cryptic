require "test_helper"

class SynchronizationTest < ActiveSupport::TestCase
  def build_sync(**attrs)
    Synchronization.new({ status: "success", source_url: "https://ejemplo.com/v1/cryptics.json",
                          version: "2026-11-17.1" }.merge(attrs))
  end

  test "una sincronización exitosa es válida" do
    assert build_sync.valid?
  end

  test "el estado tiene que ser uno de los definidos" do
    sync = build_sync(status: "a_medias")

    assert_not sync.valid?
    assert sync.errors.of_kind?(:status, :inclusion)
  end

  test "una exitosa o sin cambios necesita la versión; una fallida necesita el error" do
    assert_not build_sync(version: nil).valid?
    assert_not build_sync(status: "unchanged", version: nil).valid?
    assert build_sync(status: "failed", version: nil, error_message: "Timeout").valid?
    assert_not build_sync(status: "failed", version: nil, error_message: nil).valid?
  end

  test "las cantidades no pueden ser negativas" do
    assert_not build_sync(created_count: -1).valid?
  end

  test "la base rechaza estados y cantidades inválidos aunque se saltee la validación" do
    sync = build_sync
    sync.save!

    assert_raises(ActiveRecord::StatementInvalid) { sync.update_column(:status, "a_medias") }
    assert_raises(ActiveRecord::StatementInvalid) { sync.update_column(:rejected_count, -1) }
  end

  test "last_successful_version ignora las fallidas y las sin cambios" do
    build_sync(version: "v1").save!
    build_sync(status: "unchanged", version: "v1").save!
    build_sync(status: "failed", version: nil, error_message: "Timeout").save!

    assert_equal "v1", Synchronization.last_successful_version
  end

  test "summary resume el resultado en castellano" do
    sync = build_sync(created_count: 42, rejected_count: 2)
    assert_equal "Versión 2026-11-17.1: 42 creados, 0 actualizados, 0 desactivados y 2 rechazados.", sync.summary

    failed = build_sync(status: "failed", error_message: "No se pudo conectar con la fuente.")
    assert_equal "La sincronización falló y no se modificó nada. No se pudo conectar con la fuente.", failed.summary
  end
end
