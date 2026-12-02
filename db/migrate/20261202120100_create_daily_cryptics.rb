# Qué críptico fue el del día, para cada fecha (#28).
#
# La elección es determinística a partir de la fecha, pero se guarda la primera vez
# que se pide: así, si a la tarde se sincroniza el catálogo y cambia la cantidad de
# crípticos, el del día NO cambia y sigue siendo el mismo para todos.
class CreateDailyCryptics < ActiveRecord::Migration[8.1]
  def change
    create_table :daily_cryptics do |t|
      t.date :date, null: false
      t.references :cryptic, null: false, foreign_key: true

      t.timestamps
    end

    # Un solo críptico por día.
    add_index :daily_cryptics, :date, unique: true
  end
end
