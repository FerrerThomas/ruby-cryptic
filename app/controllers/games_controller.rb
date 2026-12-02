# Flujo de partida del sitio público (#12). Escrito a mano, sin scaffold.
#
#   GET   /jugar                  elegir dificultad (o retomar la partida sin terminar)
#   POST  /partidas               asigna al azar un críptico de esa dificultad
#   GET   /partidas/:id           pendiente: botón Jugar · en curso: enunciado · terminada: explicación
#   PATCH /partidas/:id/empezar   botón Jugar: recién ahí arranca el reloj (en el servidor)
#
# Un jugador tiene como mucho una partida sin terminar: mientras la tenga, /jugar
# lo lleva a esa. Así, si cierra la pestaña, al volver retoma la misma.
class GamesController < ApplicationController
  allow_unauthenticated_access
  # Sin jugador lo manda a elegir nombre y después lo devuelve acá (PlayerIdentification).
  before_action :require_player
  before_action :set_game, only: %i[ show start ]

  def new
    if (game = unfinished_game)
      redirect_to game
    else
      @difficulties = Difficulty.ordered
      @available = Game.available_cryptics(current_player).group(:difficulty_id).count
    end
  end

  def create
    return redirect_to(unfinished_game) if unfinished_game

    difficulty = Difficulty.find_by(key: params[:difficulty])
    return redirect_to(play_path, alert: "Elegí una dificultad.") unless difficulty

    if (game = Game.assign(current_player, difficulty))
      redirect_to game
    else
      redirect_to play_path, alert: "Ya jugaste todos los crípticos de dificultad #{difficulty.name}. Probá con otra."
    end
  end

  def show
  end

  # Si ya había empezado no hace nada: el reloj no se reinicia.
  def start
    @game.start! if @game.pending?
    redirect_to @game
  end

  private
    # Solo sus propias partidas: la de otro jugador da 404.
    def set_game
      @game = current_player.games.includes(cryptic: %i[ difficulty cryptic_type ]).find(params[:id])
    end

    def unfinished_game
      @unfinished_game ||= current_player.games.unfinished.first
    end
end
