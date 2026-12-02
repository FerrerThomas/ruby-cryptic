# Los ejemplos de la página «Cómo se juega» (config/how_to_play.yml), uno por tipo de
# juego de palabras. Es un objeto Ruby común: no tiene tabla.
#
# El enunciado prohíbe que los ejemplos sean crípticos activos del catálogo, para no
# regalar respuestas. Por eso son inventados y, además, .visible deja afuera cualquier
# ejemplo cuya respuesta, o una de las piezas que su explicación revela (PEZ y UÑA en
# PEZUÑA), sea la respuesta de un críptico activo: si la cátedra agrega uno así, el
# ejemplo deja de mostrarse solo.
#
#   HowToPlayExample.all.first.answer   # => "PARTO"
#   HowToPlayExample.visible            # => los que se pueden mostrar hoy
class HowToPlayExample
  FILE = Rails.root.join("config/how_to_play.yml")

  ATTRIBUTES = %i[ type_key name what hints statement enumeration answer definitions indicators material pieces explanation ].freeze

  attr_reader(*ATTRIBUTES)

  def self.all
    YAML.load_file(FILE).map { |type_key, data| new(type_key: type_key, **data.symbolize_keys) }
  end

  def self.visible(active_answers = Cryptic.active.pluck(:answer))
    taken = active_answers.to_set { |answer| TextNormalizer.letters(answer) }
    all.reject { |example| example.revealed_words.any? { |word| taken.include?(word) } }
  end

  def initialize(**attributes)
    ATTRIBUTES.each { |name| instance_variable_set("@#{name}", attributes.fetch(name)) }
  end

  # Las palabras que el ejemplo deja a la vista: su respuesta y sus piezas, normalizadas.
  def revealed_words
    [ answer, *pieces ].map { |word| TextNormalizer.letters(word) }
  end

  # Como un críptico del catálogo, para pasarle sus mismas validaciones (los tests lo usan).
  def to_cryptic(difficulty: Difficulty.ordered.first)
    Cryptic.new(source_id: "ejemplo-#{type_key}", statement: statement, enumeration: enumeration, answer: answer,
                definitions: definitions, indicators: indicators, material: material, explanation: explanation,
                cryptic_type: CrypticType.find_by(key: type_key), difficulty: difficulty, origin: "ejemplo")
  end
end
