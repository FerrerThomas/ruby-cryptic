# Registro de cada sincronización del catálogo de crípticos (la crea CrypticSynchronizer).
#
#   sync = CrypticSynchronizer.call(user: Current.user)
#   sync.status         # => "success", "unchanged" o "failed"
#   sync.created_count  # => 42
#   sync.rejections     # => [{ "id" => "cr-103", "reason" => "Material no tiene ..." }]
#   sync.summary        # => "Versión 2026-11-17.1: 42 creados, 0 actualizados, ..."
class Synchronization < ApplicationRecord
  COUNTS = %i[created_count updated_count deactivated_count rejected_count].freeze

  # Vacío si la sincronización se corrió desde los seeds o la consola.
  belongs_to :user, optional: true

  # success: se procesó el catálogo. unchanged: misma versión que la última exitosa.
  # failed: no se pudo traer o leer el catálogo (no se tocó nada).
  enum :status, { success: "success", unchanged: "unchanged", failed: "failed" }, validate: true

  validates :source_url, presence: true
  validates :version, presence: true, unless: :failed?
  validates :error_message, presence: true, if: :failed?
  validates(*COUNTS, numericality: { only_integer: true, greater_than_or_equal_to: 0 })

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  # La versión de la última sincronización que procesó el catálogo.
  # Si la API sigue en esa versión, no hay nada que sincronizar.
  def self.last_successful_version
    success.order(:id).last&.version
  end

  def summary
    case status
    when "success"
      "Versión #{version}: #{created_count} creados, #{updated_count} actualizados, " \
        "#{deactivated_count} desactivados y #{rejected_count} rechazados."
    when "unchanged"
      "Sin cambios: la versión #{version} ya estaba sincronizada."
    when "failed"
      "La sincronización falló y no se modificó nada. #{error_message}"
    end
  end
end
