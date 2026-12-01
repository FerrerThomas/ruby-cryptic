class Admin::DashboardController < Admin::BaseController
  # Es la página de inicio del backend para todos los roles (y adonde se redirige
  # cuando alguien no tiene permiso), así que la ve también el editor de puntajes.
  allow_score_editor

  PREVIEW_DAYS = 6

  def index
    # Críptico del día (#28): el de hoy (queda fijo) y los que saldrían los próximos días.
    @daily_cryptic = DailyCryptic.today
    @upcoming = (1..PREVIEW_DAYS).map do |days|
      date = Date.current + days
      [ date, DailyCryptic.preview(date) ]
    end
  end
end
