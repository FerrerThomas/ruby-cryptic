# «Empezar como otro jugador»: este navegador se olvida del jugador actual (borra la
# cookie) y pasa a elegir un nombre nuevo, desde cero.
#
# El jugador NO se borra: su historial queda en la base y sigue contando en la tabla
# de posiciones. Lo que se destruye es su «sesión» en este navegador, como el «Cerrar
# sesión» del admin (SessionsController#destroy): se borra la cookie y se le cambia
# el token en la base, así ya nadie puede jugar con él (ver forget_player).
class PlayerSessionsController < ApplicationController
  allow_unauthenticated_access
  before_action :require_player

  def destroy
    forget_player
    # 303 (see_other): después de un DELETE, el navegador pide la página siguiente con GET.
    redirect_to new_player_path, status: :see_other, notice: "Listo, empezás de cero. Elegí el nombre de tu nuevo jugador."
  end
end
