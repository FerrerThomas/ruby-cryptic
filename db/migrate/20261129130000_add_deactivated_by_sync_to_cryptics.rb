# Distingue por qué un críptico está desactivado:
# - true: lo desactivó la sincronización porque ya no venía en la fuente.
#   Si vuelve a aparecer, la sincronización lo reactiva.
# - false: está activo, o lo desactivó un admin a mano. La sincronización respeta esa decisión.
class AddDeactivatedBySyncToCryptics < ActiveRecord::Migration[8.1]
  def change
    add_column :cryptics, :deactivated_by_sync, :boolean, null: false, default: false
  end
end
