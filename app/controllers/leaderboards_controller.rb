# Tabla de posiciones. Es pública: se ve aunque el jugador no haya elegido nombre.
class LeaderboardsController < ApplicationController
  allow_unauthenticated_access

  def show
  end
end
