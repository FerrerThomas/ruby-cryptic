require "test_helper"

class GamesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @player = Player.create!(name: "Tester")
  end

  # --- Sin jugador ---

  test "sin nombre, /jugar manda a elegirlo y después vuelve a /jugar" do
    get play_path
    assert_redirected_to new_player_path

    post player_path, params: { player: { name: "Recién llegado" } }
    assert_redirected_to play_url
  end

  test "sin nombre no se puede crear ni ver una partida" do
    post games_path, params: { difficulty: "facil" }
    assert_redirected_to new_player_path

    get game_path(games(:pedrito_mate))
    assert_redirected_to new_player_path
  end

  # --- Elegir dificultad y asignar críptico ---

  test "con jugador, /jugar muestra las tres dificultades" do
    sign_in_player(@player)
    get play_path

    assert_response :success
    assert_match "Fácil", response.body
    assert_match "Medio", response.body
    assert_match "Avanzado", response.body
  end

  test "asigna un críptico activo de esa dificultad y la partida queda pendiente" do
    sign_in_player(@player)

    assert_difference "@player.games.count", 1 do
      post games_path, params: { difficulty: "facil" }
    end

    game = @player.games.last
    assert_redirected_to game_path(game)
    assert game.pending?
    assert_equal cryptics(:mate), game.cryptic
  end

  test "nunca asigna uno inactivo ni uno que ya jugó" do
    played = create_cryptic("av-1", :avanzado)
    create_cryptic("av-2", :avanzado, active: false)
    expected = create_cryptic("av-3", :avanzado)
    finished_game(@player, played)
    sign_in_player(@player)

    post games_path, params: { difficulty: "avanzado" }

    assert_equal expected, @player.games.pending.last.cryptic
  end

  test "si no quedan crípticos de esa dificultad avisa y no crea la partida" do
    sign_in_player(@player)

    assert_no_difference "Game.count" do
      post games_path, params: { difficulty: "avanzado" }
    end
    assert_redirected_to play_path
    assert_match "Ya jugaste todos", flash[:alert]
  end

  test "una dificultad inexistente no crea la partida" do
    sign_in_player(@player)

    assert_no_difference "Game.count" do
      post games_path, params: { difficulty: "imposible" }
    end
    assert_redirected_to play_path
  end

  # --- Retomar ---

  test "con una partida sin terminar, /jugar la retoma y no asigna otra" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    sign_in_player(@player)

    get play_path
    assert_redirected_to game_path(game)

    assert_no_difference "Game.count" do
      post games_path, params: { difficulty: "avanzado" }
    end
    assert_redirected_to game_path(game)
  end

  # --- Jugar ---

  test "pendiente: muestra el botón Jugar pero no el enunciado" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    sign_in_player(@player)

    get game_path(game)

    assert_response :success
    assert_match "Jugar", response.body
    assert_no_match cryptics(:mate).statement, response.body
  end

  test "Jugar arranca el reloj y muestra enunciado y enumeración, sin respuesta ni pistas" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    sign_in_player(@player)

    patch start_game_path(game)
    assert_redirected_to game_path(game)
    assert game.reload.in_progress?
    assert game.started_at.present?

    follow_redirect!
    mate = cryptics(:mate)
    assert_match mate.statement, response.body
    assert_match mate.enumeration, response.body
    assert_no_match mate.answer, response.body
    assert_no_match mate.explanation, response.body
    assert_no_match mate.help_text, response.body
  end

  test "apretar Jugar de nuevo no reinicia el reloj" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    game.start!(10.minutes.ago)
    started = game.started_at
    sign_in_player(@player)

    patch start_game_path(game)

    assert_equal started, game.reload.started_at
  end

  # --- Terminada ---

  test "terminada: muestra la respuesta, los puntos y la explicación" do
    game = finished_game(@player, cryptics(:mate))
    sign_in_player(@player)

    get game_path(game)

    assert_match cryptics(:mate).answer, response.body
    assert_match "80 puntos", response.body
    assert_match "esconde MATE", response.body
  end

  # --- Menú ---

  test "«Jugar» queda marcado en /jugar y en la partida" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    sign_in_player(@player)

    get game_path(game)
    assert_select "nav.site-nav a.is-active[aria-current=page]", count: 1, text: "Jugar"

    game.start!
    game.update!(status: :surrendered, points: 0)
    get play_path
    assert_select "nav.site-nav a.is-active[aria-current=page]", count: 1, text: "Jugar"
  end

  # --- Seguridad ---

  test "no puede ver ni empezar la partida de otro jugador" do
    sign_in_player(@player)

    get game_path(games(:pedrito_mate))
    assert_response :not_found

    patch start_game_path(games(:pedrito_mate))
    assert_response :not_found
    assert games(:pedrito_mate).reload.pending?
  end

  private
    # Crea un críptico sin pasar por las validaciones del juego de palabras.
    def create_cryptic(source_id, difficulty, active: true)
      Cryptic.new(
        source_id: source_id, statement: "Enunciado #{source_id}", enumeration: "(4)", answer: "CASA",
        definitions: [ "Enunciado" ], indicators: [], material: [],
        cryptic_type: cryptic_types(:oculta), difficulty: difficulties(difficulty),
        origin: "Test", active: active
      ).tap { |cryptic| cryptic.save!(validate: false) }
    end

    def finished_game(player, cryptic)
      player.games.create!(cryptic: cryptic, status: :solved, started_at: 1.minute.ago,
                           solved_at: Time.current, attempts_count: 1, points: 80)
    end
end
