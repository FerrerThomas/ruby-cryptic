class CreatePlayers < ActiveRecord::Migration[8.1]
  def change
    # Un jugador del sitio público. No tiene cuenta ni contraseña: lo identifica
    # el token que se guarda en una cookie firmada.
    create_table :players do |t|
      t.string :name, null: false             # como lo eligió: "Pedrito"
      t.string :normalized_name, null: false  # en minúsculas, para la unicidad: "pedrito"
      t.string :token, null: false            # lo que guarda la cookie
      t.boolean :blocked, null: false, default: false # nombre ofensivo, bloqueado por un admin

      t.timestamps
    end

    add_index :players, :token, unique: true
    # Único sin distinguir mayúsculas. No se usa lower(name) porque el lower de
    # SQLite solo convierte letras ASCII ("ÑANDÚ" quedaría "ÑandÚ").
    add_index :players, :normalized_name, unique: true

    # length() de SQLite cuenta caracteres, no bytes ("Ñandú" mide 5).
    add_check_constraint :players, "length(name) BETWEEN 3 AND 20", name: "players_name_length"
    add_check_constraint :players, "name = trim(name)", name: "players_name_trimmed"
  end
end
