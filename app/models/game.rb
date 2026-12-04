# Una partida: un jugador jugando un críptico. Cada críptico se juega una sola vez
# por jugador. El tiempo y los puntos los calcula siempre el servidor.
#
#   game = player.games.create!(cryptic: cryptic) # pending: asignado, sin reloj
#   game.start!                                   # in_progress: apretó Jugar
#   game.elapsed_seconds                          # => 42.0 (sigue corriendo)
#   game.attempts_left                            # => 5
#   game.submit_answer!("Mate")                   # => :solved (o :wrong, :out_of_attempts)
#   game.surrender!                               # => true: se rindió, 0 puntos
#   game.take_hint!                               # => :taken (la siguiente pista)
#
# Estados:
#   pending      asignado, todavía no apretó Jugar (no ve el enunciado)
#   in_progress  apretó Jugar; el reloj corre aunque cierre la pestaña
#   solved       acertó: tiene solved_at y los puntos guardados
#   surrendered  se rindió, o erró los 5 intentos: 0 puntos
class Game < ApplicationRecord
  MAX_ATTEMPTS = 5
  MAX_HINTS = ScoreCalculator::MAX_HINTS

  belongs_to :player
  belongs_to :cryptic

  enum :status, { pending: "pending", in_progress: "in_progress",
                  solved: "solved", surrendered: "surrendered" }, validate: true

  validates :cryptic_id, uniqueness: { scope: :player_id, message: "ya lo jugó este jugador" }
  validates :attempts_count, numericality: { only_integer: true, in: 0..MAX_ATTEMPTS }
  validates :hints_used, numericality: { only_integer: true, in: 0..MAX_HINTS }
  validates :started_at, presence: true, unless: :pending?
  validates :started_at, absence: true, if: :pending?
  validates :solved_at, presence: true, if: :solved?
  validates :solved_at, absence: true, unless: :solved?
  validate :solved_after_started
  validate :points_match_status

  # Las que todavía se pueden jugar: al volver, el jugador retoma esta.
  scope :unfinished, -> { where(status: %w[pending in_progress]) }
  scope :finished, -> { where(status: %w[solved surrendered]) }

  # Los crípticos que el jugador todavía puede jugar: activos y nunca jugados por él.
  def self.available_cryptics(player)
    Cryptic.active.where.not(id: player.games.select(:cryptic_id))
  end

  # Le asigna al azar un críptico disponible de esa dificultad.
  # Devuelve la partida pendiente, o nil si no le queda ninguno.
  def self.assign(player, difficulty)
    cryptic = available_cryptics(player).where(difficulty: difficulty).order(Arel.sql("RANDOM()")).first
    player.games.create!(cryptic: cryptic) if cryptic
  end

  # Le asigna el críptico del día (#28): el mismo para todos.
  # Devuelve nil si no hay críptico del día o si ya lo jugó.
  def self.assign_daily(player)
    cryptic = DailyCryptic.today
    player.games.create!(cryptic: cryptic) if cryptic && !player.games.exists?(cryptic: cryptic)
  end

  # Apretó Jugar: recién ahí arranca el reloj. Llamarlo de nuevo no lo reinicia.
  def start!(now = Time.current)
    return if started_at

    # Deja guardado el críptico del día de hoy: si resuelve pasada la medianoche,
    # daily? lo encuentra para la fecha en que apretó Jugar y vale el doble igual.
    DailyCryptic.today
    update!(status: :in_progress, started_at: now)
  end

  # Una respuesta del jugador (#13). Se valida acá, en el servidor: la respuesta correcta
  # nunca llega al navegador antes de terminar. Devuelve qué pasó:
  #
  #   :solved           acertó: guarda la hora, actualiza la racha y calcula los puntos
  #   :wrong            erró, pero le quedan intentos
  #   :out_of_attempts  erró el quinto: la partida se cierra con 0 puntos, como al rendirse
  #   :blank            no escribió ninguna letra: no gasta un intento
  #   :not_playing      la partida no está en curso (sin empezar o ya terminada)
  #
  # with_lock: dos respuestas al mismo tiempo (doble clic) no gastan el mismo intento dos
  # veces ni resuelven dos veces.
  def submit_answer!(guess, now = Time.current)
    with_lock do
      return :not_playing unless in_progress?
      return :blank if TextNormalizer.letters(guess).empty?

      self.attempts_count += 1

      if cryptic.correct_answer?(guess)
        solve!(now)
        :solved
      elsif attempts_left.zero?
        update!(status: :surrendered, points: ScoreCalculator::SURRENDER_POINTS)
        :out_of_attempts
      else
        save!
        :wrong
      end
    end
  end

  # Las pistas escalonadas (#14), siempre en este orden. Con hints_used = 2 ya vio
  # el tipo y la definición. Cada una resta puntos (ver ScoreCalculator).
  HINTS = %i[ type definition wordplay help ].freeze

  # Pide la siguiente pista. Devuelve:
  #
  #   :taken        la sumó: hints_used ahora dice cuántas vio
  #   :no_more      ya vio las cuatro
  #   :not_playing  la partida no está en curso
  #
  # with_lock: un doble clic no cobra dos pistas.
  def take_hint!
    with_lock do
      return :not_playing unless in_progress?
      return :no_more unless hints_left.positive?

      update!(hints_used: hints_used + 1)
      :taken
    end
  end

  # ¿Ya vio esta pista? Terminada la partida se ve todo: la respuesta ya no es secreta.
  #
  #   game.hint_revealed?(:definition) # => true si pidió 2 pistas o más
  def hint_revealed?(hint)
    finished? || HINTS.index(hint) < hints_used
  end

  # La próxima pista que puede pedir, o nil si ya las vio todas.
  def next_hint
    HINTS[hints_used] if hints_left.positive?
  end

  # Botón Rendirse (#15): revela la respuesta y la explicación y suma 0 puntos.
  # Solo mientras está en curso: sin apretar Jugar todavía no vio el críptico, y una
  # terminada ya terminó. Devuelve si se rindió. La racha no cambia (solo cuenta acertar).
  def surrender!
    with_lock do
      return false unless in_progress?

      update!(status: :surrendered, points: ScoreCalculator::SURRENDER_POINTS)
    end
  end

  # Se quedó sin intentos (no se rindió con el botón).
  def out_of_attempts?
    surrendered? && attempts_left.zero?
  end

  def unfinished?
    pending? || in_progress?
  end

  def finished?
    solved? || surrendered?
  end

  # Segundos desde que apretó Jugar hasta que acertó (o hasta ahora si sigue jugando).
  # nil si todavía no empezó.
  def elapsed_seconds(now = Time.current)
    return unless started_at

    (solved_at || now) - started_at
  end

  # El día en que se jugó: cuando la resolvió, o cuando empezó si se rindió (las rendidas
  # no guardan la hora en que terminó, y updated_at no sirve: los seeds crean hoy partidas
  # de días anteriores). Player#recent_finished_games ordena con la misma regla.
  def played_on
    (solved_at || started_at)&.to_date
  end

  def attempts_left
    MAX_ATTEMPTS - attempts_count
  end

  def hints_left
    MAX_HINTS - hints_used
  end

  # ¿Es el críptico del día? (#28) Cuenta el día en que apretó Jugar.
  # Si todavía no empezó, se fija en hoy: si lo empieza ahora, vale el doble.
  def daily?
    DailyCryptic.daily?(cryptic, (started_at || Time.current).to_date)
  end

  private
    # Acertó: el tiempo oficial va de started_at a now, la racha cuenta el día en que
    # resolvió (hora Argentina) y los puntos quedan guardados, así un cambio posterior
    # en la configuración no los recalcula.
    def solve!(now)
      streak_days = StreakTracker.record!(player, on: now.to_date)

      self.status = :solved
      self.solved_at = now
      self.points = ScoreCalculator.call(
        cryptic_type: cryptic.cryptic_type,
        difficulty: cryptic.difficulty,
        elapsed_seconds: now - started_at,
        hints_used: hints_used,
        streak_days: streak_days,
        daily: daily?
      )
      save!
    end

    def solved_after_started
      return unless solved_at && started_at && solved_at < started_at

      errors.add(:solved_at, "no puede ser anterior al inicio")
    end

    # Abiertas sin puntos, resuelta 10 o más, rendida 0.
    def points_match_status
      if unfinished?
        errors.add(:points, "se guardan recién al terminar") unless points.nil?
      elsif solved?
        errors.add(:points, "tienen que ser al menos #{ScoreCalculator::MIN_POINTS}") unless points.to_i >= ScoreCalculator::MIN_POINTS
      elsif surrendered?
        errors.add(:points, "tienen que ser 0 al rendirse") unless points == ScoreCalculator::SURRENDER_POINTS
      end
    end
end
