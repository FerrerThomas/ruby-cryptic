# Si el críptico puede salir como «críptico del día» (#28).
# Por defecto sí: así funciona apenas se sincroniza el catálogo.
# El admin puede sacar alguno (por ejemplo, uno muy difícil o con un error).
# La sincronización no lo toca: es una decisión del admin.
class AddDailyEligibleToCryptics < ActiveRecord::Migration[8.1]
  def change
    add_column :cryptics, :daily_eligible, :boolean, null: false, default: true
  end
end
