# Tabla de posiciones. Es pública: se ve aunque el jugador no haya elegido nombre.
#
#   GET /tabla                                  «Esta semana», todas las dificultades
#   GET /tabla?tab=historico&difficulty=medio   «Histórico», solo crípticos medios
#   GET /tabla?tab=rachas                       «Mejores rachas» (sin filtro de dificultad)
class LeaderboardsController < ApplicationController
  allow_unauthenticated_access

  def show
    @difficulties = Difficulty.ordered
    difficulty = @difficulties.find { |candidate| candidate.key == params[:difficulty] }
    @leaderboard = Leaderboard.new(tab: params[:tab], difficulty: difficulty)
    @current_row = @leaderboard.row_for(current_player)
  end
end
