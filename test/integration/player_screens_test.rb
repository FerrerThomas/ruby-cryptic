require "test_helper"

# Pantallas del jugador: elegir nombre, cambiarlo y empezar como otro.
class PlayerScreensTest < ActionDispatch::IntegrationTest
  # --- Elegir nombre (primera visita) ---

  test "sin jugador, el encabezado invita a elegir nombre y el formulario se ve" do
    get new_player_path

    assert_response :success
    assert_select ".site-player--new", text: /Nombre\s+Elegí el tuyo/
    assert_select "form[action=?] input[name=?]", player_path, "player[name]"
  end

  test "elegir un nombre crea el jugador, lo recuerda en la cookie y lo saluda" do
    assert_difference "Player.count", 1 do
      post player_path, params: { player: { name: "  Lucía  " } }
    end

    assert_redirected_to root_url
    assert cookies[:player_token].present?, "guarda el token en la cookie"
    follow_redirect!
    assert_select ".alert-success", text: /Hola, Lucía/
    assert_select ".site-player", text: /Lucía/
  end

  test "un nombre inválido no crea jugador y marca el error en el campo" do
    assert_no_difference "Player.count" do
      post player_path, params: { player: { name: "Al" } }
    end

    assert_response :unprocessable_content
    assert_select "input.is-invalid[name=?]", "player[name]"
    assert_select ".invalid-feedback", text: /demasiado corto/
  end

  test "si el nombre está tomado avisa y sugiere una variante" do
    post player_path, params: { player: { name: "PEDRITO" } }

    assert_response :unprocessable_content
    assert_select ".invalid-feedback", text: /ya está en uso. Probá con «PEDRITO_2»/
  end

  test "quien ya tiene jugador no puede crear otro sin pasar por el aviso" do
    sign_in_player players(:pedrito)

    get new_player_path
    assert_redirected_to edit_player_path

    assert_no_difference "Player.count" do
      post player_path, params: { player: { name: "Otro" } }
    end
    assert_redirected_to edit_player_path
  end

  test "si una página pide jugador, primero elige nombre y después vuelve a esa página" do
    get edit_player_path
    assert_redirected_to new_player_path

    post player_path, params: { player: { name: "Lucía" } }
    assert_redirected_to edit_player_url
  end

  # --- Cambiar el nombre ---

  test "un jugador bloqueado puede cambiarse el nombre, pero el bloqueado nadie lo puede elegir" do
    ofensivo = players(:ofensivo)
    sign_in_player ofensivo

    patch player_path, params: { player: { name: "NombreLindo" } }
    assert_redirected_to edit_player_path
    assert_equal "NombreLindo", ofensivo.reload.name

    cookies.delete(PlayerIdentification::COOKIE_NAME.to_s)
    post player_path, params: { player: { name: "nombrefeo" } }
    assert_response :unprocessable_content
    assert_select "#player_name_error", text: /no está disponible/
  end

  test "cambiar el nombre conserva el jugador, su token y sus partidas" do
    nandu = players(:nandu)
    sign_in_player nandu

    assert_no_changes -> { [ nandu.reload.token, nandu.games.count ] } do
      patch player_path, params: { player: { name: "Ñandú Veloz" } }
    end

    assert_redirected_to edit_player_path
    assert_equal "Ñandú Veloz", nandu.reload.name
    follow_redirect!
    assert_select ".alert-success", text: /ahora te llamás Ñandú Veloz/
    assert_select ".site-player", text: /Ñandú Veloz/
  end

  test "si el nombre nuevo es inválido, no se cambia y el encabezado sigue con el guardado" do
    sign_in_player players(:pedrito)

    patch player_path, params: { player: { name: "Ñandú" } }

    assert_response :unprocessable_content
    assert_equal "Pedrito", players(:pedrito).reload.name
    assert_select ".invalid-feedback", text: /ya está en uso/
    assert_select ".site-player", text: /Pedrito/
  end

  # --- Empezar como otro jugador ---

  test "la página del jugador muestra el aviso de que no se puede recuperar y pide confirmación" do
    sign_in_player players(:pedrito)

    get edit_player_path

    assert_select ".player-danger", text: /No se puede deshacer/
    assert_select "form[action=?][data-turbo-confirm*=?]", player_session_path, "Pedrito"
    assert_select "form[action=?] input[name=_method][value=delete]", player_session_path
  end

  test "empezar como otro olvida al jugador en este navegador pero no lo borra" do
    nandu = players(:nandu)
    sign_in_player nandu

    assert_no_difference [ "Player.count", "Game.count" ] do
      delete player_session_path
    end

    assert_redirected_to new_player_path
    get edit_player_path
    assert_redirected_to new_player_path, "sin la cookie ya no es Ñandú"

    # Desde cero: un jugador nuevo, distinto de Ñandú.
    post player_path, params: { player: { name: "Nuevo" } }
    assert_not_equal nandu.id, Player.find_by!(name: "Nuevo").id
    get edit_player_path
    assert_select ".site-player", text: /Nuevo/
  end

  test "después de empezar de cero, la cookie vieja ya no sirve aunque alguien la haya copiado" do
    nandu = players(:nandu)
    sign_in_player nandu
    delete player_session_path
    assert cookies[:player_token].blank?, "borra la cookie"

    # Vuelve a mandar la cookie con el token viejo (nandu en memoria todavía lo tiene).
    sign_in_player nandu
    get edit_player_path

    assert_redirected_to new_player_path
    assert_not_equal nandu.token, nandu.reload.token
  end

  test "empezar de cero sin jugador lleva a elegir nombre" do
    delete player_session_path

    assert_redirected_to new_player_path
  end

  test "cambiar el nombre no deja tocar otros campos del jugador" do
    pedrito = players(:pedrito)
    sign_in_player pedrito

    patch player_path, params: { player: { name: "Pedro", blocked: "1", token: "otro-token" } }

    pedrito.reload
    assert_equal "Pedro", pedrito.name
    assert_not pedrito.blocked?
    assert_equal "token-de-pedrito", pedrito.token
  end

  test "un HEAD también recuerda a dónde volver (Rails lo atiende como un GET)" do
    head edit_player_path
    assert_redirected_to new_player_path

    post player_path, params: { player: { name: "Lucía" } }
    assert_redirected_to edit_player_url
  end

  test "solo vuelve a páginas pedidas con GET después de elegir nombre" do
    patch player_path, params: { player: { name: "Algo" } }
    assert_redirected_to new_player_path

    post player_path, params: { player: { name: "Lucía" } }
    assert_redirected_to root_url
  end

  test "el error queda asociado al campo para los lectores de pantalla" do
    post player_path, params: { player: { name: "Al" } }

    assert_select "input[name=?][aria-invalid=true][aria-describedby~=player_name_error]", "player[name]"
    assert_select "#player_name_error", text: /demasiado corto/
  end

  test "empezar de cero funciona aunque el nombre guardado ya no pase las validaciones" do
    player = Player.create!(name: "Viejito")
    Player.where(id: player.id).update_all("name = 'Pedrito' || char(160), normalized_name = 'pedrito' || char(160)")
    sign_in_player player.reload

    delete player_session_path

    assert_redirected_to new_player_path
    assert_not_equal player.token, player.reload.token
  end

  test "el aviso de que falta elegir nombre se muestra como advertencia, no como éxito" do
    get edit_player_path
    follow_redirect!

    assert_select ".alert-danger", text: /Primero elegí un nombre/
    assert_select ".alert-success", 0
  end
end
