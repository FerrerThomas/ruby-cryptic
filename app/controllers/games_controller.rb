# Flujo de partida del sitio público (#12). Escrito a mano, sin scaffold.
#
#   GET   /jugar                  elegir dificultad (o retomar la partida sin terminar)
#   POST  /partidas               asigna al azar un críptico de esa dificultad
#   GET   /partidas/:id           pendiente: botón Jugar · en curso: enunciado · terminada: explicación
#   PATCH /partidas/:id/empezar   botón Jugar: recién ahí arranca el reloj (en el servidor)
#   POST  /partidas/:id/responder un intento de respuesta, validado acá (#13)
#   PATCH /partidas/:id/rendirse  botón Rendirse: revela la respuesta y suma 0 (#15)
#   POST  /partidas/:id/pista     la siguiente pista; se ve con un Turbo Frame (#14)
#
# Un jugador tiene como mucho una partida sin terminar: mientras la tenga, /jugar
# lo lleva a esa. Así, si cierra la pestaña, al volver retoma la misma.
class GamesController < ApplicationController
  MAX_ANSWER_LENGTH = 100 # ninguna respuesta del catálogo es más larga

  allow_unauthenticated_access
  # Sin jugador lo manda a elegir nombre y después lo devuelve acá (PlayerIdentification).
  before_action :require_player
  before_action :set_game, only: %i[ show start answer surrender hint ]

  def new
    if (game = unfinished_game)
      redirect_to game
    else
      @difficulties = Difficulty.ordered
      @available = Game.available_cryptics(current_player).group(:difficulty_id).count
      @daily_cryptic = DailyCryptic.today
      @daily_played = @daily_cryptic && current_player.games.exists?(cryptic: @daily_cryptic)
    end
  end

  def create
    return redirect_to(unfinished_game) if unfinished_game
    return create_daily if params[:daily]

    difficulty = Difficulty.find_by(key: params[:difficulty])
    return redirect_to(play_path, alert: "Elegí una dificultad.") unless difficulty

    if (game = Game.assign(current_player, difficulty))
      redirect_to game
    else
      redirect_to play_path, alert: "Ya jugaste todos los crípticos de dificultad #{difficulty.name}. Probá con otra."
    end
  rescue ActiveRecord::RecordNotUnique
    # Doble clic: el otro pedido ya le asignó una partida (la base admite una sola sin terminar).
    redirect_to current_player.games.unfinished.first || play_path
  end

  def show
  end

  # Si ya había empezado no hace nada: el reloj no se reinicia.
  def start
    @game.start! if @game.pending?
    redirect_to @game
  end

  # Nunca se manda la respuesta correcta: solo si acertó o cuántos intentos le quedan.
  # Al terminar, la vista de la partida muestra la respuesta y la explicación.
  def answer
    guess = params[:answer].to_s.first(MAX_ANSWER_LENGTH)

    case @game.submit_answer!(guess)
    when :solved
      redirect_to @game, notice: "¡Correcto! Sumaste #{helpers.pluralize(@game.points, "punto", plural: "puntos")}."
    when :wrong
      redirect_to @game, alert: "«#{guess.strip}» no es. Te #{@game.attempts_left == 1 ? "queda 1 intento" : "quedan #{@game.attempts_left} intentos"}."
    when :out_of_attempts
      redirect_to @game # la vista ya dice «Se terminaron los intentos»
    when :blank
      redirect_to @game, alert: "Escribí una respuesta."
    else
      redirect_to @game, alert: (@game.pending? ? "Primero apretá Jugar." : nil)
    end
  end

  # La vista de la partida terminada ya dice «Te rendiste» y muestra la respuesta.
  # Sobre una partida sin empezar o ya terminada no hace nada.
  def surrender
    @game.surrender!
    redirect_to @game
  end

  # El botón está dentro del Turbo Frame del enunciado: Turbo sigue la redirección y
  # reemplaza solo ese frame (el enunciado con las partes marcadas y la lista de pistas),
  # sin recargar la página ni borrar lo que esté escribiendo en la respuesta.
  def hint
    @game.take_hint!
    redirect_to @game
  end

  private
    # Botón «Jugar el críptico del día» (#28).
    def create_daily
      if (game = Game.assign_daily(current_player))
        redirect_to game
      else
        redirect_to play_path, alert: "Ya jugaste el críptico del día. Volvé mañana por otro."
      end
    end

    # Solo sus propias partidas: la de otro jugador da 404.
    def set_game
      @game = current_player.games.includes(cryptic: %i[ difficulty cryptic_type ]).find(params[:id])
    end

    def unfinished_game
      @unfinished_game ||= current_player.games.unfinished.first
    end
end
