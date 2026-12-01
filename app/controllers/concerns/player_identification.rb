# Identifica al jugador del sitio público con el token guardado en una cookie
# firmada. El navegador solo guarda ese token: los puntos, partidas y rachas
# están en la base.
#
# Firmada (cookies.signed) quiere decir que Rails le agrega una firma hecha con
# el secret_key_base. Si alguien edita el valor a mano, la firma no coincide y
# Rails descarta la cookie: no se puede hacer pasar por otro jugador.
module PlayerIdentification
  extend ActiveSupport::Concern

  COOKIE_NAME = :player_token

  included do
    helper_method :current_player
  end

  private
    # El jugador de este navegador, o nil si todavía no eligió nombre.
    def current_player
      Current.player ||= find_player_by_cookie
    end

    def find_player_by_cookie
      token = cookies.signed[COOKIE_NAME]
      Player.find_by(token: token) if token
    end

    # Después de crear al jugador: lo recuerda en este navegador.
    # permanent: dura 20 años. httponly: el JavaScript de la página no la puede leer.
    def remember_player(player)
      Current.player = player
      cookies.signed.permanent[COOKIE_NAME] = { value: player.token, httponly: true, same_site: :lax }
    end

    # «Empezar como otro jugador»: este navegador se olvida del jugador.
    # El jugador queda en la base (y en la tabla de posiciones), pero ya nadie puede usarlo.
    def forget_player
      Current.player = nil
      cookies.delete(COOKIE_NAME)
    end
end
