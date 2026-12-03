# Jugadores del sitio público (#24): listado con su puntaje y su racha, para bloquear
# nombres ofensivos (Admin::Players::BlocksController) y reiniciar la tabla de posiciones
# (Admin::LeaderboardResetsController). Solo para admins (no tiene allow_score_editor):
# si el editor de puntajes escribe la URL a mano, Admin::BaseController lo rechaza.
class Admin::PlayersController < Admin::BaseController
  def index
    # Puntaje y racha actual en la misma consulta (ver los scopes de Player).
    # includes: el nombre bloqueado de todos en una consulta más, no una por fila.
    # Por nombre, ordenado en Ruby (ver Player#name_sort_key): SQLite compara bytes y
    # pondría «Ñandú» después de «Zoe».
    @players = Player.with_total_points.with_current_streak.includes(:blocked_name).to_a.sort_by(&:name_sort_key)
    @leaderboard_reset_at = Setting.current.leaderboard_reset_at
  end
end
