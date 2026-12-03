class CreateBlockedNames < ActiveRecord::Migration[8.1]
  def change
    # Nombres ofensivos que bloqueó el admin (#24). Se guardan aparte del jugador para que
    # sigan bloqueados aunque él se cambie el nombre: nadie puede volver a elegirlos.
    create_table :blocked_names do |t|
      # El jugador al que se le bloqueó. Uno por jugador: al desbloquearlo, el nombre se libera.
      t.references :player, null: false, foreign_key: true, index: { unique: true }
      t.string :name, null: false
      # En minúsculas, para comparar sin distinguir mayúsculas (igual que players.normalized_name).
      t.string :normalized_name, null: false
      t.timestamps
    end

    add_index :blocked_names, :normalized_name, unique: true
    # Las mismas reglas que el nombre en players: entre 3 y 20 caracteres y sin espacios en los bordes.
    add_check_constraint :blocked_names, "length(name) BETWEEN 3 AND 20 AND name = trim(name)",
                         name: "blocked_names_name_rules"

    # Los jugadores que ya estaban bloqueados (por ejemplo, Troll99 de los seeds) guardan su
    # nombre actual como bloqueado. Solo al migrar: al revertir, la tabla se borra entera.
    up_only do
      execute <<~SQL
        INSERT INTO blocked_names (player_id, name, normalized_name, created_at, updated_at)
        SELECT id, name, normalized_name, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP FROM players WHERE blocked = 1
      SQL
    end
  end
end
