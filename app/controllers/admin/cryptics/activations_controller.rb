# Activar (POST) y desactivar (DELETE) un críptico a mano. Solo admins.
#
# Es un recurso aparte en vez de una acción «toggle» en CrypticsController:
# así cada acción hace una sola cosa y las rutas siguen siendo REST.
class Admin::Cryptics::ActivationsController < Admin::BaseController
  before_action :set_cryptic

  def create
    @cryptic.activate!
    redirect_back_or_to admin_cryptic_path(@cryptic), notice: "Se activó «#{@cryptic.source_id}»: vuelve a aparecer en el juego."
  end

  def destroy
    @cryptic.deactivate!
    redirect_back_or_to admin_cryptic_path(@cryptic), notice: "Se desactivó «#{@cryptic.source_id}»: ya no aparece en el juego."
  end

  private
    def set_cryptic
      @cryptic = Cryptic.find(params[:cryptic_id])
    end
end
