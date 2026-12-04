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
  # El nombre que le bloqueó el admin (#24), aunque después se lo haya cambiado.
  has_one :blocked_name, dependent: :destroy

  # "Sin espacios al principio ni al final": se sacan antes de validar y guardar (ver clean_name).
  normalizes :name, with: ->(name) { clean_name(name) }

  # Las reglas del nombre se validan al crear el jugador y cuando el nombre cambia. Guardar
  # otra cosa (el token al empezar de cero, la racha al acertar) no lo vuelve a validar: si
  # no, un nombre guardado antes de que existiera una regla (por ejemplo, con un espacio
  # invisible) haría fallar esos guardados con un error 500. La base sigue protegiendo el
  # nombre con su índice único y sus CHECK.
  with_options if: :name_needs_validation? do
    # allow_blank: si está vacío alcanza con el error de presence, sin sumar "es demasiado corto".
    validates :name, presence: true, length: { in: NAME_LENGTH, allow_blank: true },
                     format: { without: /[[:cntrl:]]/, message: "no puede tener saltos de línea ni caracteres especiales" }
    validate :name_not_taken
  end
  validates :blocked, inclusion: { in: [ true, false ] }
  # Racha (la actualiza StreakTracker). Las mismas reglas que los CHECK de la base.
  validates :streak_days, :best_streak_days, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :streak_consistent

  # La copia en minúsculas se calcula al guardar. Es before_save y no before_validation
  # porque save(validate: false) y update_attribute no validan, pero sí guardan: así la
  # copia nunca queda desactualizada y el índice único siempre protege. Se recalcula solo
  # si el nombre cambia (o al crear): recalcularla al guardar otra cosa podría hacer chocar
  # un nombre viejo con otro jugador en el índice único.
  before_save :set_normalized_name, if: :name_needs_validation?

  # Agrega la columna current_streak_days: la racha actual calculada en SQL, con la misma
  # regla que #current_streak (viva si resolvió hoy o ayer). Para ordenar en la tabla de
  # posiciones y en el backend: streak_days solo, guardado, puede ser una racha ya cortada.
  scope :with_current_streak, ->(today = Date.current) {
    select(arel_table[Arel.star], Arel.sql(sanitize_sql_array([
      "CASE WHEN players.last_played_on >= ? THEN players.streak_days ELSE 0 END AS current_streak_days", today.yesterday
    ])))
  }

  # Los bloqueados no aparecen en la tabla de posiciones.
  scope :unblocked, -> { where(blocked: false) }
  scope :blocked, -> { where(blocked: true) }

  # Agrega la columna total_points: la suma de los puntos de todas sus partidas resueltas
  # (0 si no resolvió ninguna). Para el listado del backend; es una subconsulta, así no se
  # repite el jugador ni hace falta GROUP BY.
  scope :with_total_points, -> {
    select(arel_table[Arel.star],
           "(#{Game.solved.where("games.player_id = players.id").select("COALESCE(SUM(games.points), 0)").to_sql}) AS total_points")
  }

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

  # ¿Hay otro jugador con ese nombre, o es un nombre bloqueado? Sin distinguir mayúsculas.
  # (Así la sugerencia nunca propone un nombre bloqueado.)
  def self.name_taken?(name, except: nil)
    where(normalized_name: normalize_name(name)).where.not(id: except).exists? || BlockedName.include?(name)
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

  # La racha que se ve hoy. La guardada sigue viva si resolvió un críptico hoy o ayer
  # (todavía está a tiempo de seguirla); si pasó un día entero sin resolver, se perdió.
  def current_streak(today = Date.current)
    last_played_on && last_played_on >= today.yesterday ? streak_days : 0
  end

  # El admin bloquea un nombre ofensivo (#24): el jugador deja de aparecer en la tabla de
  # posiciones y su nombre se guarda en blocked_names, así nadie puede volver a elegirlo
  # aunque él se lo cambie. Sigue bloqueado hasta que el admin lo desbloquee. Puede seguir
  # jugando: el enunciado solo lo saca de la tabla.
  # Bloquear a alguien que ya está bloqueado no hace nada (por ejemplo, si el admin vuelve
  # atrás y aprieta el botón viejo, o si dos admins lo bloquean a la vez). with_lock
  # recarga el jugador dentro de la transacción, así el segundo ve que ya está bloqueado.
  def block!
    with_lock do
      next if blocked?

      update!(blocked: true)
      create_blocked_name!(name: name)
    end
  end

  # Para deshacer un bloqueo por error: vuelve a la tabla con todos sus puntos y el nombre
  # que se le había bloqueado se libera.
  def unblock!
    transaction do
      update!(blocked: false)
      blocked_name&.destroy!
    end
  end

  def played_today?(today = Date.current)
    last_played_on == today
  end

  # Los días (hora Argentina) en que resolvió al menos un críptico, desde `since`.
  def solved_days(since: nil)
    scope = games.solved
    scope = scope.where(solved_at: since.beginning_of_day..) if since
    scope.pluck(:solved_at).map(&:to_date).to_set
  end

  # Sus últimas partidas terminadas, la más reciente primero, con el mismo criterio que
  # Game#played_on (en SQL, para ordenar). id desc desempata dos del mismo momento.
  def recent_finished_games(limit = 10)
    games.finished.includes(:cryptic)
         .order(Arel.sql("COALESCE(games.solved_at, games.started_at) DESC"), id: :desc).limit(limit)
  end

  # Para ordenar por nombre como en el diccionario: sin mayúsculas ni tildes, y la ñ
  # después de la n («n{» porque «{» va después de la «z» en ASCII).
  def name_sort_key
    [ I18n.transliterate(normalized_name.gsub("ñ", "n{")), normalized_name ]
  end

  def to_s = name

  private
    def set_normalized_name
      self.normalized_name = self.class.normalize_name(name) if name
    end

    # Si el nombre está tomado, se avisa y se sugiere una variante.
    # Si lo tiene un jugador bloqueado es un nombre ofensivo: no se sugiere una variante.
    # Un jugador nuevo siempre (si no, uno sin nombre no se validaría: nada → nada no es un
    # cambio), y uno guardado solo si le cambian el nombre.
    def name_needs_validation?
      new_record? || will_save_change_to_name?
    end

    def name_not_taken
      return if name.blank?
      # Un nombre que bloqueó el admin no lo puede volver a elegir nadie, ni quien lo tenía.
      return add_name_taken_error(blocked_owner: true) if BlockedName.include?(name)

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

    # Nunca jugó: racha 0 y sin fecha. Jugó: racha de al menos 1 y con fecha.
    # La mejor racha nunca puede ser menor que la actual.
    def streak_consistent
      if last_played_on.nil? != streak_days.to_i.zero?
        errors.add(:streak_days, "tiene que ser 0 si nunca resolvió un críptico, y al menos 1 si resolvió")
      end
      errors.add(:best_streak_days, "no puede ser menor que la racha actual") if best_streak_days.to_i < streak_days.to_i
    end
end
