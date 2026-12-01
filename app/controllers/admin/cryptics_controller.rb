# Listado y detalle de los crípticos. Solo para admins (no tiene allow_score_editor):
# si el editor de puntajes escribe la URL a mano, Admin::BaseController lo rechaza.
#
# Los crípticos no se crean ni se editan acá: vienen de la fuente (CrypticSynchronizer).
# Lo único que puede hacer el admin es activarlos o desactivarlos (Admin::Cryptics::ActivationsController).
class Admin::CrypticsController < Admin::BaseController
  def index
    @filters = filter_params
    @cryptics = Cryptic.filter_by(@filters)
                       .includes(:cryptic_type, :difficulty)
                       .order(:source_id)
                       .to_a
    # Estadísticas de todos los crípticos de la tabla en UNA consulta (no una por fila).
    @stats = CrypticStats.for(@cryptics.map(&:id))

    @cryptic_types = CrypticType.ordered
    @difficulties = Difficulty.ordered
    @origins = Cryptic.origins
  end

  def show
    @cryptic = Cryptic.find(params[:id])
    @stats = CrypticStats.for([ @cryptic.id ])[@cryptic.id]
  end

  private
    # Los filtros llegan por la URL (?difficulty_id=2&status=active), así se pueden
    # compartir o guardar como favorito. Solo se aceptan estas cuatro claves.
    def filter_params
      params.permit(:difficulty_id, :cryptic_type_id, :status, :origin).to_h.symbolize_keys
    end
end
