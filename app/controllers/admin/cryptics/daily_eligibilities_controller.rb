# Permitir (POST) o sacar (DELETE) un críptico de los que pueden salir como
# críptico del día (#28). Solo admins. Mismo patrón que ActivationsController.
#
# No cambia el críptico del día de hoy (ya quedó fijo): afecta a los días siguientes.
class Admin::Cryptics::DailyEligibilitiesController < Admin::BaseController
  before_action :set_cryptic

  def create
    @cryptic.update!(daily_eligible: true)
    redirect_back_or_to admin_cryptic_path(@cryptic), notice: "«#{@cryptic.source_id}» puede salir como críptico del día."
  end

  def destroy
    @cryptic.update!(daily_eligible: false)
    redirect_back_or_to admin_cryptic_path(@cryptic), notice: "«#{@cryptic.source_id}» ya no va a salir como críptico del día."
  end

  private
    def set_cryptic
      @cryptic = Cryptic.find(params[:cryptic_id])
    end
end
