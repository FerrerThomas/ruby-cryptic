class CreateSynchronizations < ActiveRecord::Migration[8.1]
  def change
    create_table :synchronizations do |t|
      # El admin que la hizo. Vacío si se corrió desde los seeds o la consola.
      t.references :user, foreign_key: true
      t.string :status, null: false                  # success / unchanged / failed
      t.string :source_url, null: false              # de dónde se trajo
      t.string :version                              # "version" del catálogo (vacío si falló)
      t.integer :created_count, null: false, default: 0
      t.integer :updated_count, null: false, default: 0
      t.integer :deactivated_count, null: false, default: 0
      t.integer :rejected_count, null: false, default: 0
      t.json :rejections, null: false, default: []   # [{ "id" => "cr-103", "reason" => "..." }]
      t.text :error_message                          # por qué falló (red, JSON, ...)
      t.timestamps                                   # created_at = fecha de la sincronización
    end

    add_index :synchronizations, :status
    add_check_constraint :synchronizations, "status IN ('success', 'unchanged', 'failed')",
                         name: "synchronizations_status_check"
    add_check_constraint :synchronizations,
                         "created_count >= 0 AND updated_count >= 0 AND deactivated_count >= 0 AND rejected_count >= 0",
                         name: "synchronizations_counts_not_negative"
    add_check_constraint :synchronizations, "json_type(rejections) = 'array'",
                         name: "synchronizations_rejections_is_array"
  end
end
