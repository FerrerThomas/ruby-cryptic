# Un jugador del sitio público. No crea cuenta ni contraseña: en su primera
# visita elige un nombre y el sitio guarda su token en una cookie firmada
# (ver PlayerIdentification). Los puntos, partidas y rachas son del jugador,
# no del nombre, así que cambiar el nombre no pierde nada.
#
#   player = Player.create!(name: " Pedrito ")
#   player.name                       # => "Pedrito"
#   player.token                      # => "pX3k..." (lo genera has_secure_token)
#   Player.suggest_name("PEDRITO")    # => "PEDRITO_2"
class Player < ApplicationRecord
  NAME_LENGTH = 3..20

  # Genera un token aleatorio y único al crear el jugador (lo que va en la cookie).
  has_secure_token :token

  # Sus partidas. Si se borrara el jugador, se van con él.
  has_many :games, dependent: :destroy

  # "Sin espacios al principio ni al final": se sacan antes de validar y guardar (ver clean_name).
  normalizes :name, with: ->(name) { clean_name(name) }

  # allow_blank: si está vacío alcanza con el error de presence, sin sumar "es demasiado corto".
  validates :name, presence: true, length: { in: NAME_LENGTH, allow_blank: true },
                   format: { without: /[[:cntrl:]]/, message: "no puede tener saltos de línea ni caracteres especiales" }
  validate :name_not_taken
  validates :blocked, inclusion: { in: [ true, false ] }

  # La copia en minúsculas se calcula al guardar. Es before_save y no before_validation
  # porque save(validate: false) y update_attribute no validan, pero sí guardan: así la
  # copia nunca queda desactualizada y el índice único siempre protege.
  before_save :set_normalized_name

  # Los bloqueados no aparecen en la tabla de posiciones.
  scope :unblocked, -> { where(blocked: false) }
  scope :blocked, -> { where(blocked: true) }

  # Un nombre libre parecido al pedido: "Pedrito" → "Pedrito_2", "Pedrito_3"...
  # Si hace falta, recorta el nombre para no pasarse de 20 caracteres.
  def self.suggest_name(name, except: nil)
    base = name.to_s.strip

    (2..).each do |number|
      suffix = "_#{number}"
      candidate = base.first(NAME_LENGTH.max - suffix.length) + suffix
      return candidate unless name_taken?(candidate, except: except)
    end
  end

  # ¿Hay otro jugador con ese nombre, sin distinguir mayúsculas?
  def self.name_taken?(name, except: nil)
    where(normalized_name: normalize_name(name)).where.not(id: except).exists?
  end

  # El nombre como se guarda. Saca los espacios de los bordes, también los que strip no
  # ve (el espacio duro U+00A0 y otros espacios Unicode), así "Pedrito" con un espacio
  # invisible no pasa por otro jugador. NFC: "ú" queda como una sola letra aunque llegue
  # como u + tilde, para que "Ñandú" no pueda existir dos veces.
  def self.clean_name(name)
    name.to_s.unicode_normalize(:nfc).gsub(/\A[[:space:]]+|[[:space:]]+\z/, "")
  end

  # Para comparar sin distinguir mayúsculas. downcase de Ruby entiende Unicode: "ÑANDÚ" → "ñandú".
  def self.normalize_name(name)
    clean_name(name).downcase
  end

  # Guarda el jugador. Si otro tomó el mismo nombre en el mismo instante, las dos
  # validaciones pasan y el índice único de la base frena al segundo con
  # RecordNotUnique: acá se convierte en el mismo error de "nombre en uso" que da
  # la validación, en vez de un error 500.
  def save_with_unique_name
    save
  rescue ActiveRecord::RecordNotUnique
    add_name_taken_error(blocked_owner: false)
    false
  end

  def to_s = name

  private
    def set_normalized_name
      self.normalized_name = self.class.normalize_name(name) if name
    end

    # Si el nombre está tomado, se avisa y se sugiere una variante.
    # Si lo tiene un jugador bloqueado es un nombre ofensivo: no se sugiere una variante.
    def name_not_taken
      return if name.blank?

      owner = self.class.where.not(id: id).find_by(normalized_name: self.class.normalize_name(name))
      add_name_taken_error(blocked_owner: owner.blocked?) if owner
    end

    def add_name_taken_error(blocked_owner:)
      if blocked_owner
        errors.add(:name, :taken, message: "no está disponible. Elegí otro")
      else
        errors.add(:name, :taken, message: "ya está en uso. Probá con «#{self.class.suggest_name(name, except: id)}»")
      end
    end
end
