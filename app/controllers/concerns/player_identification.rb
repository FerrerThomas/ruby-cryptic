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

    # before_action para las páginas que necesitan un jugador (jugar, cambiar el nombre).
    # Si todavía no eligió nombre lo manda a elegirlo y, al terminar, lo devuelve a donde
    # iba (after_choosing_name_url). Mismo patrón que require_authentication del admin.
    def require_player
      return if current_player

      # Solo pedidos que leen (GET, y HEAD que Rails atiende con la misma acción): volver
      # después a un POST o un DELETE no tendría sentido.
      session[:return_to_after_choosing_name] = request.url if request.get? || request.head?
      # alert y no notice: es un aviso de que falta algo (se muestra con el triángulo de
      # advertencia), no la confirmación de algo que salió bien (verde con tilde).
      redirect_to new_player_path, alert: "Primero elegí un nombre para jugar."
    end

    def after_choosing_name_url
      session.delete(:return_to_after_choosing_name) || root_url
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
      # Además de borrar la cookie, se le cambia el token en la base: si alguien se
      # hubiera copiado la cookie vieja, deja de valer. El jugador y sus partidas no
      # cambian (regenerate_token viene con has_secure_token).
      current_player&.regenerate_token
      Current.player = nil
      cookies.delete(COOKIE_NAME)
    end
end
