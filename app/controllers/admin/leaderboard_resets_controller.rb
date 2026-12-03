# Reiniciar la tabla de posiciones (#24). Solo admins. No borra partidas: guarda el
# momento del reinicio (Setting#reset_leaderboard!) y la tabla cuenta desde ahí.
class Admin::LeaderboardResetsController < Admin::BaseController
  def create
    Setting.current.reset_leaderboard!
    redirect_to admin_players_path, notice: "Se reinició la tabla de posiciones: desde ahora solo cuentan los crípticos resueltos a partir de este momento."
  end
end
