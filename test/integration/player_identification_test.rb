require "test_helper"

# Prueba el concern PlayerIdentification con un controlador que solo existe en
# este test (las pantallas reales del jugador están en otro issue).
class PlayerIdentificationTest < ActionDispatch::IntegrationTest
  class PlayersTestController < ApplicationController
    allow_unauthenticated_access

    def show
      render plain: current_player&.name.to_s
    end

    def remember
      remember_player(Player.find(params[:id]))
      head :ok
    end

    def forget
      forget_player
      head :ok
    end
  end

  test "sin cookie no hay jugador actual" do
    with_test_routes do
      get "/test_player"
      assert_equal "", response.body
    end
  end

  test "después de recordarlo, lo identifica en los siguientes pedidos" do
    with_test_routes do
      post "/test_player/#{players(:pedrito).id}"
      get "/test_player"

      assert_equal "Pedrito", response.body
    end
  end

  test "la cookie es httponly, same_site lax y permanente" do
    with_test_routes do
      post "/test_player/#{players(:pedrito).id}"

      set_cookie = response.headers["Set-Cookie"]
      assert_match(/player_token=/, set_cookie)
      assert_match(/httponly/i, set_cookie)
      assert_match(/samesite=lax/i, set_cookie)
      assert_match(/expires=/i, set_cookie)
    end
  end

  # Firmada no es lo mismo que cifrada: el contenido se puede leer (está en Base64),
  # pero si se cambia, la firma deja de coincidir y Rails descarta la cookie.
  test "la cookie firmada se puede leer pero no modificar" do
    with_test_routes do
      post "/test_player/#{players(:pedrito).id}"
      data, signature = CGI.unescape(cookies[:player_token]).split("--")
      payload = JSON.parse(Base64.strict_decode64(data))

      # Se puede leer: adentro está el token de Pedrito, sin cifrar.
      assert_equal players(:pedrito).token, JSON.parse(Base64.strict_decode64(payload["_rails"]["message"]))

      # Control: armada de nuevo sin cambios, sigue valiendo (el test no pasa por armarla mal).
      cookies[:player_token] = "#{Base64.strict_encode64(payload.to_json)}--#{signature}"
      get "/test_player"
      assert_equal "Pedrito", response.body

      # Se cambia por el token de Ñandú, dejando la firma original.
      payload["_rails"]["message"] = Base64.strict_encode64(players(:nandu).token.to_json)
      cookies[:player_token] = "#{Base64.strict_encode64(payload.to_json)}--#{signature}"
      get "/test_player"

      assert_equal "", response.body
    end
  end

  test "una cookie sin firma se descarta" do
    with_test_routes do
      # El token correcto, pero sin firma: Rails no lo acepta.
      cookies[:player_token] = players(:pedrito).token
      get "/test_player"

      assert_equal "", response.body
    end
  end

  test "olvidar al jugador borra la cookie pero no al jugador" do
    with_test_routes do
      post "/test_player/#{players(:pedrito).id}"
      delete "/test_player"
      get "/test_player"

      assert_equal "", response.body
      assert Player.exists?(players(:pedrito).id)
    end
  end

  private
    # Rutas que solo existen durante el bloque, para el controlador de prueba.
    def with_test_routes
      with_routing do |routes|
        routes.draw do
          scope controller: "player_identification_test/players_test" do
            get "test_player", action: :show
            post "test_player/:id", action: :remember
            delete "test_player", action: :forget
          end
        end

        yield
      end
    end
end
