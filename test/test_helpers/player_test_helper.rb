# Para los tests de integración del sitio público: entrar como un jugador.
# La cookie va firmada igual que la que pone PlayerIdentification#remember_player.
#
#   play_as players(:pedrito)
module PlayerTestHelper
  def play_as(player)
    ActionDispatch::TestRequest.create.cookie_jar.tap do |cookie_jar|
      cookie_jar.signed[PlayerIdentification::COOKIE_NAME] = player.token
      cookies[PlayerIdentification::COOKIE_NAME.to_s] = cookie_jar[PlayerIdentification::COOKIE_NAME]
    end
  end
end

ActiveSupport.on_load(:action_dispatch_integration_test) do
  include PlayerTestHelper
end
