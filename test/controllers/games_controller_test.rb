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

  # --- Responder (#13) ---

  test "en curso muestra el formulario de respuesta" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    game.start!
    sign_in_player(@player)

    get game_path(game)

    assert_select "form[action=?]", answer_game_path(game) do
      assert_select "input[name=answer]"
    end
  end

  test "una respuesta incorrecta avisa cuántos intentos quedan, sin revelar la correcta" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    game.start!
    sign_in_player(@player)

    post answer_game_path(game), params: { answer: "cama" }

    assert_redirected_to game_path(game)
    assert_match "quedan 4 intentos", flash[:alert]
    follow_redirect!
    assert_no_match cryptics(:mate).answer, response.body
    assert_no_match cryptics(:mate).explanation, response.body
  end

  test "al acertar muestra la respuesta, los puntos y la explicación" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    game.start!
    sign_in_player(@player)

    post answer_game_path(game), params: { answer: "Maté" }

    assert_redirected_to game_path(game)
    assert game.reload.solved?
    assert_match "¡Correcto!", flash[:notice]
    follow_redirect!
    assert_match "esconde MATE", response.body
    assert_match "#{game.points} puntos", response.body
  end

  test "al errar el quinto intento se revela la respuesta" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    game.start!
    game.update!(attempts_count: 4)
    sign_in_player(@player)

    post answer_game_path(game), params: { answer: "cama" }

    assert game.reload.out_of_attempts?
    follow_redirect!
    assert_match "Se terminaron los intentos", response.body
    assert_match "esconde MATE", response.body
  end

  test "una respuesta vacía no gasta un intento" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    game.start!
    sign_in_player(@player)

    post answer_game_path(game), params: { answer: "  " }

    assert_redirected_to game_path(game)
    assert_equal 0, game.reload.attempts_count
  end

  test "no se puede responder una partida sin empezar ni la de otro jugador" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    sign_in_player(@player)

    post answer_game_path(game), params: { answer: "mate" }
    assert game.reload.pending?

    post answer_game_path(games(:pedrito_mate)), params: { answer: "mate" }
    assert_response :not_found
  end

  test "el tipo de críptico no se ve hasta terminar: es la primera pista" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    sign_in_player(@player)

    get game_path(game)
    assert_no_match cryptic_types(:oculta).name, response.body

    game.start!
    get game_path(game)
    assert_no_match cryptic_types(:oculta).name, response.body

    post answer_game_path(game), params: { answer: "mate" }
    follow_redirect!
    assert_match cryptic_types(:oculta).name, response.body
  end

  test "responder antes de apretar Jugar avisa que falta empezar" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    sign_in_player(@player)

    post answer_game_path(game), params: { answer: "mate" }

    assert_redirected_to game_path(game)
    assert_equal "Primero apretá Jugar.", flash[:alert]
  end

  test "la respuesta se escribe en las casillas: una por letra de la enumeración" do
    game = start_game # MATE: (4)
    get game_path(game)

    assert_select "form.game-answer[data-controller=answer-tiles]" do
      assert_select "[data-answer-tiles-target=tile]", count: 4
      assert_select "[data-answer-tiles-target=tile]", text: /\S/, count: 0 # vacías: nada de la respuesta
      assert_select "input[name=answer][data-answer-tiles-target=input]"
    end
  end

  # --- Rendirse (#15) ---

  test "en curso está el botón Rendirse, con confirmación" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    game.start!
    sign_in_player(@player)

    get game_path(game)

    assert_select "form[action=?][data-turbo-confirm][data-confirm-title][data-confirm-button=Rendirme]", surrender_game_path(game) do
      assert_select "button", text: /Rendirse/
    end
  end

  test "pendiente no muestra el botón Rendirse" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    sign_in_player(@player)

    get game_path(game)

    assert_select "form[action=?]", surrender_game_path(game), count: 0
  end

  test "rendirse revela la respuesta y la explicación y suma 0 puntos" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    game.start!
    sign_in_player(@player)

    patch surrender_game_path(game)

    assert_redirected_to game_path(game)
    assert game.reload.surrendered?
    assert_equal 0, game.points

    follow_redirect!
    assert_match "Te rendiste", response.body
    assert_match cryptics(:mate).answer, response.body
    assert_match "esconde MATE", response.body
  end

  test "no se puede rendir en una partida sin empezar ni en la de otro jugador" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    sign_in_player(@player)

    patch surrender_game_path(game)
    assert game.reload.pending?

    patch surrender_game_path(games(:pedrito_mate))
    assert_response :not_found
    assert games(:pedrito_mate).reload.pending?
  end

  test "después de rendirse, /jugar deja elegir otra dificultad" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    game.start!
    sign_in_player(@player)

    patch surrender_game_path(game)
    get play_path

    assert_response :success
    assert_match "Fácil", response.body
  end

  # --- Pistas (#14) ---

  test "en curso hay un botón para pedir la primera pista, dentro del Turbo Frame" do
    game = start_game
    get game_path(game)

    assert_select "turbo-frame[id=?]", "clue_game_#{game.id}" do
      assert_select "form[action=?]", hint_game_path(game) do
        assert_select "button", text: /Pedir pista 1 de 4/
      end
    end
  end

  test "sin pedir pistas no se ve ninguna" do
    game = start_game
    get game_path(game)

    assert_no_match cryptic_types(:oculta).name, response.body
    assert_no_match cryptics(:mate).help_text, response.body
    assert_select "mark", count: 0
  end

  test "pista 1: el tipo" do
    game = start_game

    post hint_game_path(game)
    assert_redirected_to game_path(game)
    assert_equal 1, game.reload.hints_used

    follow_redirect!
    assert_select ".game-hints__item--type", text: /Oculta/
    assert_select "mark", count: 0
    assert_select "button", text: /Pedir pista 2 de 4/
  end

  test "pista 2: la definición queda marcada en el enunciado" do
    game = start_game(hints_used: 1)

    post hint_game_path(game)
    follow_redirect!

    assert_select "mark.howto-mark--definicion", text: "la infusión argentina"
    assert_select "mark.howto-mark--indicador", count: 0
    assert_select "mark.howto-mark--material", count: 0
  end

  test "pista 3: se marcan el indicador y el material" do
    game = start_game(hints_used: 2)

    post hint_game_path(game)
    follow_redirect!

    assert_select "mark.howto-mark--definicion", text: "la infusión argentina"
    assert_select "mark.howto-mark--indicador", text: "esconde"
    assert_select "mark.howto-mark--material", text: "cama tejida"
    assert_no_match cryptics(:mate).help_text, response.body
  end

  test "pista 4: la ayuda, y ya no se pueden pedir más" do
    game = start_game(hints_used: 3)

    post hint_game_path(game)
    follow_redirect!

    assert_match cryptics(:mate).help_text, response.body
    assert_select "form[action=?]", hint_game_path(game), count: 0
    assert_match "Ya viste las 4 pistas", response.body
  end

  test "las pistas nunca revelan la respuesta ni la explicación" do
    game = start_game(hints_used: 3)

    post hint_game_path(game)
    follow_redirect!

    assert_no_match cryptics(:mate).explanation, response.body
    assert_no_match(/MATE/, response.body)
  end

  test "no se piden pistas en una partida sin empezar ni en la de otro jugador" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    sign_in_player(@player)

    post hint_game_path(game)
    assert_equal 0, game.reload.hints_used

    post hint_game_path(games(:pedrito_mate))
    assert_response :not_found
  end

  # --- Cronómetro (#18) ---

  test "en curso hay un cronómetro que arranca desde el tiempo del servidor" do
    travel_to Time.zone.local(2026, 12, 10, 15)
    game = start_game
    game.update!(started_at: 75.seconds.ago)

    get game_path(game)

    assert_select "[data-controller=cronometro][data-cronometro-elapsed-value='75'][data-cronometro-reference-value='60']" do
      assert_select "time[role=timer][data-cronometro-target=display]", text: "1:15"
    end
  end

  test "pendiente y terminada no tienen cronómetro" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    sign_in_player(@player)

    get game_path(game)
    assert_select "[data-controller=cronometro]", count: 0

    game.start!
    game.surrender!
    get game_path(game)
    assert_select "[data-controller=cronometro]", count: 0
  end

  # --- Compartir (#29) ---

  test "terminada: link para compartir por WhatsApp, sin la respuesta" do
    game = finished_game(@player, cryptics(:mate))
    sign_in_player(@player)

    get game_path(game)

    link = css_select("a.game-share__link").first
    assert link, "falta el link para compartir"
    assert_match %r{\Ahttps://wa\.me/\?text=}, link["href"]
    assert_equal "_blank", link["target"]

    text = CGI.unescape(link["href"].delete_prefix("https://wa.me/?text="))
    assert_match cryptics(:mate).statement, text
    assert_match play_url, text
    assert_no_match(/\bMATE\b/i, text)
    assert_no_match cryptics(:mate).explanation, text
  end

  test "en curso no se puede compartir" do
    game = start_game
    get game_path(game)

    assert_select "a.game-share__link", count: 0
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

  # --- Críptico del día (#28). En los fixtures, MATE es el único activo: es el del día. ---

  test "/jugar muestra el botón del críptico del día" do
    sign_in_player(@player)

    get play_path

    assert_select "#daily-cryptic", /Vale el doble/
    assert_select "#daily-cryptic button", "Jugar el críptico del día"
  end

  test "el botón crea la partida con el críptico del día, el mismo para todos" do
    sign_in_player(@player)

    post games_path, params: { daily: true }

    game = @player.games.last
    assert_redirected_to game_path(game)
    assert_equal DailyCryptic.today, game.cryptic
    assert game.pending?

    follow_redirect!
    assert_match "Críptico del día (vale el doble)", response.body
  end

  test "si ya jugó el críptico del día no lo puede jugar de nuevo" do
    finished_game(@player, DailyCryptic.today)
    sign_in_player(@player)

    get play_path
    assert_select "#daily-cryptic", /Ya lo jugaste hoy/
    assert_select "#daily-cryptic button", count: 0

    assert_no_difference "@player.games.count" do
      post games_path, params: { daily: true }
    end
    assert_redirected_to play_path
    assert_equal "Ya jugaste el críptico del día. Volvé mañana por otro.", flash[:alert]
  end

  test "resolver el críptico del día vale el doble" do
    sign_in_player(@player)
    post games_path, params: { daily: true }
    game = @player.games.last
    patch start_game_path(game)

    post answer_game_path(game), params: { answer: "mate" }

    normal = ScoreCalculator.call(cryptic_type: game.cryptic.cryptic_type, difficulty: game.cryptic.difficulty,
                                  elapsed_seconds: game.reload.elapsed_seconds, hints_used: 0, streak_days: 1)
    assert game.solved?
    assert_equal normal * 2, game.points
  end

  private
    # Una partida de MATE en curso del jugador del test, con la sesión iniciada.
    def start_game(hints_used: 0)
      game = @player.games.create!(cryptic: cryptics(:mate))
      game.start!
      game.update!(hints_used: hints_used) if hints_used.positive?
      sign_in_player(@player)
      game
    end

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
