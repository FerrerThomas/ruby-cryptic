require "test_helper"

class BlockedNameTest < ActiveSupport::TestCase
  test "guarda el nombre sin espacios en los bordes y lo compara sin distinguir mayúsculas" do
    blocked = BlockedName.create!(player: players(:nandu), name: "  Ñandú ")

    assert_equal "Ñandú", blocked.name
    assert_equal "ñandú", blocked.normalized_name
    assert BlockedName.include?("ÑANDÚ")
    assert_not BlockedName.include?("Pedrito")
  end

  test "el nombre tiene entre 3 y 20 caracteres, como el de los jugadores" do
    assert_not BlockedName.new(player: players(:nandu), name: "Al").valid?
    assert_not BlockedName.new(player: players(:nandu), name: "A" * 21).valid?
    assert BlockedName.new(player: players(:nandu), name: "Ana").valid?
  end

  test "la base exige el largo y que no tenga espacios en los bordes" do
    id = blocked_names(:ofensivo).id

    [ "name = 'Al'", "name = ' NombreFeo'" ].each do |change|
      assert_raises(ActiveRecord::CheckViolation, change) { BlockedName.where(id: id).update_all(change) }
    end
  end

  test "un nombre se bloquea una sola vez" do
    duplicate = BlockedName.new(player: players(:nandu), name: "NOMBREFEO")

    assert_not duplicate.valid?
    assert duplicate.errors.of_kind?(:name, :taken)
  end

  test "la base rechaza un nombre bloqueado repetido aunque se saltee la validación" do
    duplicate = BlockedName.new(player: players(:nandu), name: "NombreFeo")

    assert_raises(ActiveRecord::RecordNotUnique) { duplicate.save(validate: false) }
  end
end
