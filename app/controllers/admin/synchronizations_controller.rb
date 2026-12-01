# Pantalla de sincronización del catálogo. Solo para admins (no tiene allow_score_editor).
#
# El controlador no tiene lógica: toda la sincronización está en CrypticSynchronizer (#6).
# Acá solo se llama al servicio y se muestra el registro que devuelve.
class Admin::SynchronizationsController < Admin::BaseController
  HISTORY_LIMIT = 50

  # Historial (las más recientes primero) y el botón «Sincronizar ahora».
  def index
    @synchronizations = Synchronization.recent.includes(:user).limit(HISTORY_LIMIT)
    @total = Synchronization.count
    @source_url = Setting.current.cryptics_source_url
  end

  # Informe de una sincronización: contadores, rechazados con motivo o el error.
  def show
    @synchronization = Synchronization.find(params[:id])
  end

  # «Sincronizar ahora». Siempre queda registrada (también si falla),
  # así que siempre se redirige al informe.
  def create
    synchronization = CrypticSynchronizer.call(user: Current.user)

    if synchronization.failed?
      redirect_to admin_synchronization_path(synchronization), alert: "La sincronización falló. No se modificó ningún críptico."
    else
      redirect_to admin_synchronization_path(synchronization), notice: "Sincronización terminada."
    end
  end
end
