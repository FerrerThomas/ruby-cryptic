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
end
