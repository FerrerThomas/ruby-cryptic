module GamesHelper
  # Las partes que se marcan en el enunciado. Es lo que espera clue_with_parts
  # (InstructionsHelper): un enunciado y sus fragmentos de cada tipo.
  ClueParts = Struct.new(:statement, :definitions, :indicators, :material)

  HINT_TITLES = {
    type: "Tipo",
    definition: "Definición",
    wordplay: "Indicador y material",
    help: "Ayuda"
  }.freeze

  # El enunciado de la partida con las partes que ya puede ver marcadas (#14):
  # con la pista 2 la definición; con la 3, además el indicador y el material.
  # Terminada la partida se marcan todas. Usa las mismas marcas que «Cómo se juega».
  def game_statement(game)
    cryptic = game.cryptic
    definitions = game.hint_revealed?(:definition) ? cryptic.definitions : []
    wordplay = game.hint_revealed?(:wordplay)
    return cryptic.statement if definitions.empty? && !wordplay

    clue_with_parts(ClueParts.new(cryptic.statement, definitions,
                                  wordplay ? cryptic.indicators : [], wordplay ? cryptic.material : []))
  end

  # Lo que dice cada pista ya vista, para la lista debajo del enunciado.
  def hint_text(game, hint)
    cryptic = game.cryptic

    case hint
    when :type then tag.strong(cryptic.cryptic_type.name)
    when :definition then "Está subrayada en el enunciado."
    when :wordplay then "El indicador va con subrayado punteado y el material, resaltado."
    when :help then cryptic.help_text.presence || "Este críptico no tiene ayuda extra."
    end
  end

  # «Pedir pista 2 de 4»
  def next_hint_label(game)
    "Pedir pista #{game.hints_used + 1} de #{Game::MAX_HINTS}"
  end

  # El cronómetro (#18) en formato reloj: 42 → "0:42", 125 → "2:05", 3725 → "1:02:05".
  # Es lo que se ve antes de que arranque el JavaScript (cronometro_controller.js),
  # que usa el mismo formato.
  def clock_time(seconds)
    total = seconds.to_i
    hours, rest = total.divmod(3600)
    minutes, secs = rest.divmod(60)

    hours.positive? ? format("%d:%02d:%02d", hours, minutes, secs) : format("%d:%02d", minutes, secs)
  end
end
