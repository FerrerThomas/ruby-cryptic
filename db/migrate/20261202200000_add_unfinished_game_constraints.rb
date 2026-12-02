# Reglas de la partida que ahora dependen de la validación de respuestas (#13):
#
# - Un jugador tiene como mucho una partida sin terminar. GamesController#create lo
#   chequea, pero dos pedidos al mismo tiempo (doble clic) pasan los dos el chequeo:
#   el índice único parcial hace que el segundo falle y el controlador lo redirige
#   a la que quedó.
# - Una partida en curso siempre tiene intentos: al errar el quinto se cierra
#   (Game#submit_answer!). Así, «rendida con 5 intentos» quiere decir «sin intentos».
class AddUnfinishedGameConstraints < ActiveRecord::Migration[8.1]
  def change
    add_index :games, :player_id, unique: true, where: "status IN ('pending', 'in_progress')",
              name: "index_games_one_unfinished_per_player"

    add_check_constraint :games, "status <> 'in_progress' OR attempts_count < 5",
                         name: "games_in_progress_has_attempts_left"
  end
end
