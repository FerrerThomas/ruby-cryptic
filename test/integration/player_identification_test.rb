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

  test "la cookie guarda el token firmado, no el token a la vista, y es httponly" do
    with_test_routes do
      post "/test_player/#{players(:pedrito).id}"

      set_cookie = response.headers["Set-Cookie"]
      assert_match(/player_token=/, set_cookie)
      assert_no_match(/player_token=#{players(:pedrito).token};/, set_cookie)
      assert_match(/httponly/i, set_cookie)
    end
  end

  test "una cookie editada a mano se descarta" do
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
