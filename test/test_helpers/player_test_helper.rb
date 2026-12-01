# Para los tests de integración del sitio público: entra como un jugador
# poniendo su token en la cookie firmada, como haría PlayerIdentification.
#
#   sign_in_player(players(:pedrito))
module PlayerTestHelper
  def sign_in_player(player)
    ActionDispatch::TestRequest.create.cookie_jar.tap do |cookie_jar|
      cookie_jar.signed[PlayerIdentification::COOKIE_NAME] = player.token
      cookies[PlayerIdentification::COOKIE_NAME.to_s] = cookie_jar[PlayerIdentification::COOKIE_NAME]
    end
  end
end

ActiveSupport.on_load(:action_dispatch_integration_test) do
  include PlayerTestHelper
end
