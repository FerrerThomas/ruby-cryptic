# Mi racha: la racha actual, la mejor, cuánto suma la racha al puntaje y el historial.
# Es del jugador: sin nombre, primero lo elige y después vuelve acá.
class StreaksController < ApplicationController
  allow_unauthenticated_access
  before_action :require_player

  RECENT_GAMES = 10

  def show
    @player = current_player
    @today = Date.current
    @calendar = StreakCalendar.new(@player, today: @today)
    @recent_games = @player.recent_finished_games(RECENT_GAMES)
  end
end
