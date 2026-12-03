# Bloquear (POST) y desbloquear (DELETE) a un jugador por su nombre ofensivo (#24).
# Solo admins. Mismo patrón que Admin::Cryptics::ActivationsController: un recurso
# aparte en vez de una acción «toggle», así las rutas siguen siendo REST.
class Admin::Players::BlocksController < Admin::BaseController
  before_action :set_player

  def create
    @player.block!
    redirect_to admin_players_path, notice: "Se bloqueó a «#{@player.name}»: ya no aparece en la tabla de posiciones."
  end

  def destroy
    @player.unblock!
    redirect_to admin_players_path, notice: "Se desbloqueó a «#{@player.name}»: vuelve a aparecer en la tabla de posiciones y su nombre bloqueado se libera."
  end

  private
    def set_player
      @player = Player.find(params[:player_id])
    end
end
