# Un nombre ofensivo que bloqueó el admin (#24). Queda bloqueado aunque el jugador se
# cambie el nombre: nadie puede volver a elegirlo, sin distinguir mayúsculas (ver
# Player#name_not_taken). Se crea con Player#block! y se borra con Player#unblock!.
#
#   BlockedName.include?("NOMBREFEO")  # => true si "NombreFeo" está bloqueado
class BlockedName < ApplicationRecord
  belongs_to :player

  # Mismas reglas que el nombre del jugador: sin espacios en los bordes y, para comparar,
  # una copia en minúsculas (como players.normalized_name).
  normalizes :name, with: ->(name) { Player.clean_name(name) }

  validates :name, presence: true, length: { in: Player::NAME_LENGTH, allow_blank: true }
  validate :name_not_blocked_yet
  validates :player_id, uniqueness: true

  # before_save y no before_validation, igual que en Player: save(validate: false) también
  # calcula la copia, así el índice único de la base siempre protege.
  before_save :set_normalized_name

  def self.include?(name)
    exists?(normalized_name: Player.normalize_name(name))
  end

  private
    def set_normalized_name
      self.normalized_name = Player.normalize_name(name)
    end

    def name_not_blocked_yet
      return if name.blank?

      taken = self.class.where.not(id: id).exists?(normalized_name: Player.normalize_name(name))
      errors.add(:name, :taken, message: "ya está bloqueado") if taken
    end
end
