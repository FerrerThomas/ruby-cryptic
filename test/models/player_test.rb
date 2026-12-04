require "test_helper"

class PlayerTest < ActiveSupport::TestCase
  test "al crearse genera un token único y no queda bloqueado" do
    player = Player.create!(name: "Lucía")

    assert player.token.present?
    assert_not_equal players(:pedrito).token, player.token
    assert_not player.blocked?
  end

  test "saca los espacios del principio y del final del nombre" do
    assert_equal "Pedro Pablo", Player.new(name: "  Pedro Pablo  ").name
  end

  test "el nombre tiene entre 3 y 20 caracteres" do
    assert_not Player.new(name: "").valid?
    assert_not Player.new(name: "Al").valid?
    assert_not Player.new(name: "   Al   ").valid?, "los espacios de los bordes no cuentan"
    assert_not Player.new(name: "a" * 21).valid?

    assert Player.new(name: "Ana").valid?
    assert Player.new(name: "a" * 20).valid?
  end

  test "el largo cuenta caracteres, no bytes" do
    assert Player.new(name: "ÑÑÑ").valid?
    assert Player.new(name: "ñ" * 20).valid?
  end

  test "el nombre es único sin distinguir mayúsculas" do
    player = Player.new(name: "PEDRITO")

    assert_not player.valid?
    assert player.errors.of_kind?(:name, :taken)
  end

  test "la unicidad sin mayúsculas también vale para letras con tilde y ñ" do
    assert_not Player.new(name: "ÑANDÚ").valid?
  end

  test "si el nombre está tomado, el error sugiere una variante" do
    player = Player.new(name: "pedrito")
    player.valid?

    assert_includes player.errors[:name].first, "pedrito_2"
  end

  test "un nombre bloqueado no se puede usar y no se sugiere una variante" do
    player = Player.new(name: "nombrefeo")
    player.valid?

    assert player.errors.of_kind?(:name, :taken)
    assert_not_includes player.errors[:name].first, "nombrefeo_2"
  end

  test "un nombre vacío da un solo error" do
    player = Player.new(name: "   ")
    player.valid?

    assert_equal 1, player.errors[:name].size
    assert player.errors.of_kind?(:name, :blank)
  end

  test "un jugador puede guardarse con su mismo nombre, o cambiarlo de mayúsculas" do
    player = players(:pedrito)

    assert player.valid?
    assert player.update(name: "PEDRITO")
    assert_equal "pedrito", player.normalized_name
  end

  test "cambiar el nombre no cambia el token" do
    player = players(:pedrito)

    assert_no_changes -> { player.reload.token } do
      player.update!(name: "Pedro")
    end
  end

  test "suggest_name agrega _2, y si está tomado sigue con _3" do
    assert_equal "Pedrito_2", Player.suggest_name("Pedrito")

    Player.create!(name: "Pedrito_2")
    assert_equal "Pedrito_3", Player.suggest_name("Pedrito")
  end

  test "suggest_name recorta el nombre para no pasarse de 20 caracteres" do
    suggestion = Player.suggest_name("a" * 20)

    assert_equal "#{"a" * 18}_2", suggestion
    assert_equal 20, suggestion.length
  end

  test "scope unblocked excluye a los bloqueados" do
    assert_includes Player.unblocked, players(:pedrito)
    assert_not_includes Player.unblocked, players(:ofensivo)
  end

  test "la base rechaza un nombre repetido aunque se saltee la validación" do
    assert_raises(ActiveRecord::RecordNotUnique) do
      Player.new(name: "PEDRITO").save!(validate: false)
    end
  end

  test "el nombre normalizado se actualiza aunque se guarde sin validar" do
    player = players(:pedrito)
    player.update_attribute(:name, "Otro")

    assert_equal "otro", player.reload.normalized_name
    assert Player.new(name: "Pedrito").valid?, "el nombre viejo queda libre"
    assert_not Player.new(name: "OTRO").valid?
  end

  test "la base rechaza un token repetido" do
    assert_raises(ActiveRecord::RecordNotUnique) do
      players(:nandu).update_column(:token, players(:pedrito).token)
    end
  end

  test "la base rechaza nombres de largo inválido" do
    assert_raises(ActiveRecord::CheckViolation) { players(:pedrito).update_column(:name, "ab") }
    assert_raises(ActiveRecord::CheckViolation) { players(:pedrito).update_column(:name, "a" * 21) }
  end

  test "la base rechaza nombres con espacios en los bordes" do
    # update_column y update_all(name: ...) aplican normalizes y sacarían los espacios.
    # Con SQL escrito a mano el valor llega tal cual a la base.
    assert_raises(ActiveRecord::CheckViolation) do
      Player.where(id: players(:pedrito).id).update_all("name = ' Pedrito'")
    end
  end

  test "save_with_unique_name convierte el choque del índice único en un error de validación" do
    # Simula la carrera: la validación no ve al otro jugador (como si se hubiera
    # creado un instante después), pero la base sí lo frena con el índice único.
    player = Player.new(name: "PEDRITO")
    player.define_singleton_method(:name_not_taken) { }

    assert_not player.save_with_unique_name
    assert player.errors.of_kind?(:name, :taken)
    assert_includes player.errors[:name].first, "PEDRITO_2"
    assert player.new_record?
  end

  test "saca también los espacios invisibles de los bordes" do
    player = Player.new(name: "\u00A0Pedrito\u2003")

    assert_equal "Pedrito", player.name
    assert_not player.valid?, "es el mismo nombre que Pedrito"
    assert player.errors.of_kind?(:name, :taken)
  end

  test "una tilde compuesta (u + ´) cuenta como la misma letra" do
    assert_not Player.new(name: "N\u0303andu\u0301").valid?, "es el mismo nombre que Ñandú"
  end

  test "no acepta saltos de línea ni caracteres de control en el nombre" do
    player = Player.new(name: "Pe\ndro")

    assert_not player.valid?
    assert player.errors.of_kind?(:name, :invalid)
  end

  # --- Racha ---

  test "la racha guardada sigue viva si resolvió hoy o ayer, y se pierde después" do
    today = Date.new(2026, 12, 10)
    player = Player.new(streak_days: 4, best_streak_days: 6)

    player.last_played_on = today
    assert_equal 4, player.current_streak(today)
    assert player.played_today?(today)

    player.last_played_on = today - 1
    assert_equal 4, player.current_streak(today), "todavía está a tiempo de seguirla hoy"
    assert_not player.played_today?(today)

    player.last_played_on = today - 2
    assert_equal 0, player.current_streak(today)
  end

  test "la racha tiene que ser coherente con el último día jugado y con la mejor racha" do
    player = players(:pedrito)

    player.assign_attributes(streak_days: 2, last_played_on: nil)
    assert_not player.valid?, "racha sin fecha"

    player.assign_attributes(streak_days: 0, last_played_on: Date.current)
    assert_not player.valid?, "fecha sin racha"

    player.assign_attributes(streak_days: 3, best_streak_days: 2, last_played_on: Date.current)
    assert_not player.valid?, "mejor racha menor que la actual"
    assert player.errors[:best_streak_days].any?
  end

  test "la base exige que la racha cuadre con el último día jugado" do
    player = players(:pedrito) # nunca jugó: racha 0, sin fecha

    assert_raises(ActiveRecord::CheckViolation) { player.update_columns(streak_days: 2, best_streak_days: 2) }
    assert_raises(ActiveRecord::CheckViolation) { player.update_columns(last_played_on: Date.current) }
  end

  test "la base exige que la mejor racha no sea menor que la actual" do
    assert_raises(ActiveRecord::CheckViolation) { players(:nandu).update_columns(best_streak_days: 0) }
  end

  test "la base rechaza una racha negativa" do
    assert_raises(ActiveRecord::CheckViolation) do
      players(:pedrito).update_columns(streak_days: -1, best_streak_days: 0, last_played_on: Date.current)
    end
  end

  test "la base rechaza tipos equivocados en las columnas de racha" do
    id = players(:nandu).id
    # SQL a mano: sin esto SQLite guardaría cualquier cosa (el modelo ya convierte los tipos).
    [ "best_streak_days = 'muchos'", "streak_days = 1.5", "last_played_on = 'ayer'", "last_played_on = '2026-02-30'" ].each do |change|
      assert_raises(ActiveRecord::CheckViolation, change) { Player.where(id: id).update_all(change) }
    end
  end

  test "sin ningún día jugado la racha actual es 0" do
    assert_equal 0, players(:pedrito).current_streak
  end

  test "with_current_streak calcula en SQL la misma racha actual que el modelo" do
    today = Date.new(2026, 12, 10)
    alive = Player.create!(name: "Viva", streak_days: 4, best_streak_days: 4, last_played_on: today - 1)
    cut = Player.create!(name: "Cortada", streak_days: 7, best_streak_days: 7, last_played_on: today - 2)

    streaks = Player.with_current_streak(today).where(id: [ alive.id, cut.id ]).to_h { |player| [ player.name, player.current_streak_days ] }

    assert_equal({ "Viva" => 4, "Cortada" => 0 }, streaks)
    assert_equal alive.current_streak(today), streaks["Viva"]
    assert_equal cut.current_streak(today), streaks["Cortada"]
  end

  # --- Un nombre guardado que ya no pasa las reglas de hoy ---

  test "un nombre viejo que ya no pasa las validaciones no impide guardar el token ni la racha" do
    legacy = legacy_player
    assert_not Player.new(name: legacy.name).valid?, "el nombre viejo ya no pasaría como nuevo"

    assert_nothing_raised { legacy.regenerate_token } # «empezar de cero»
    assert_equal 1, StreakTracker.record!(legacy.reload) # resolver un críptico
  end

  test "cambiarle el nombre a uno inválido o tomado sigue fallando" do
    legacy = legacy_player

    assert_not legacy.update(name: "Al")
    assert_not legacy.update(name: "PEDRITO")
    assert legacy.errors.of_kind?(:name, :taken)
  end

  # --- Bloqueo (#24) ---

  test "block! lo bloquea y guarda su nombre como bloqueado, sin tocar el resto" do
    nandu = players(:nandu)

    assert_no_changes -> { [ nandu.reload.name, nandu.streak_days, nandu.games.count ] } do
      nandu.block!
    end

    assert nandu.reload.blocked?
    assert_equal "Ñandú", nandu.blocked_name.name
    assert BlockedName.include?("ÑANDÚ")
  end

  test "bloquear dos veces no falla y deja un solo nombre bloqueado" do
    nandu = players(:nandu)
    nandu.block!

    assert_no_difference -> { BlockedName.count } do
      assert_nothing_raised { nandu.block! }
      assert_nothing_raised { players(:ofensivo).block! } # ya bloqueado (fixture)
    end
  end

  test "si no se puede guardar el nombre bloqueado, el jugador no queda bloqueado" do
    pedrito = players(:pedrito)
    BlockedName.create!(player: players(:nandu), name: "Pedrito") # su nombre ya figura como bloqueado

    assert_raises(ActiveRecord::RecordInvalid) { pedrito.block! }
    assert_not pedrito.reload.blocked?, "la transacción vuelve todo atrás"
  end

  test "un bloqueado puede cambiarse el nombre, sigue bloqueado y el viejo nadie lo puede elegir" do
    ofensivo = players(:ofensivo)

    assert ofensivo.update(name: "NombreLindo")
    assert ofensivo.reload.blocked?, "sigue bloqueado hasta que el admin lo desbloquee"

    nuevo = Player.new(name: "nombrefeo")
    assert_not nuevo.valid?
    assert_includes nuevo.errors[:name], "no está disponible. Elegí otro"

    assert_not players(:pedrito).update(name: "NOMBREFEO"), "tampoco cambiándose el nombre"
    assert_not ofensivo.update(name: "NombreFeo"), "ni quien lo tenía"
  end

  test "la sugerencia de nombre nunca propone uno bloqueado" do
    BlockedName.create!(player: players(:nandu), name: "Pedrito_2")

    assert_equal "Pedrito_3", Player.suggest_name("Pedrito")
  end

  test "unblock! lo desbloquea y libera el nombre que se le había bloqueado" do
    ofensivo = players(:ofensivo)
    ofensivo.update!(name: "NombreLindo")

    ofensivo.unblock!

    assert_not ofensivo.reload.blocked?
    assert_nil ofensivo.blocked_name
    assert Player.new(name: "NombreFeo").valid?
  end

  test "name_sort_key ordena como el diccionario: sin mayúsculas ni tildes y la ñ después de la n" do
    names = %w[Zoe ñandú Ángel nombre Oscar alberto].map { |name| Player.new(name: name, normalized_name: Player.normalize_name(name)) }

    assert_equal %w[alberto Ángel nombre ñandú Oscar Zoe], names.sort_by(&:name_sort_key).map(&:name)
  end

  test "with_total_points suma los puntos de las partidas resueltas, y 0 si no resolvió ninguna" do
    points = Player.with_total_points.where(id: [ players(:nandu).id, players(:pedrito).id ]).to_h { |player| [ player.name, player.total_points ] }

    assert_equal({ "Ñandú" => 80, "Pedrito" => 0 }, points) # Ñandú: MATE resuelto (80) y CAMISA rendido (no suma)
  end

  test "un jugador nuevo sin nombre sigue siendo inválido" do
    player = Player.new(name: nil)

    assert_not player.valid?
    assert player.errors.of_kind?(:name, :blank)
  end

  private
    # Un jugador con un nombre guardado antes de que existiera clean_name: termina con un
    # espacio duro (U+00A0) y choca con «Pedrito». Se carga por SQL, saltando el modelo.
    def legacy_player
      player = Player.create!(name: "Viejito")
      Player.where(id: player.id).update_all("name = 'Pedrito' || char(160), normalized_name = 'pedrito' || char(160)")
      player.reload
    end
end
