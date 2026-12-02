module InstructionsHelper
  PART_LABELS = { "definicion" => "definición", "indicador" => "indicador", "material" => "material" }.freeze

  # El enunciado de un ejemplo con sus partes marcadas: la definición, el indicador y el
  # material, cada uno con su estilo y su nombre para los lectores de pantalla.
  #
  # Con labeled: true (el ejemplo grande de «Qué es») cada parte lleva además su nombre
  # escrito debajo, como en una lámina de anatomía. Ese rótulo es aria-hidden: el lector
  # de pantalla ya lee el «(definición)» oculto y no tiene que oírlo dos veces.
  def clue_with_parts(example, labeled: false)
    statement = example.statement
    marks = { "definicion" => example.definitions, "indicador" => example.indicators, "material" => example.material }
              .flat_map { |kind, fragments| Array(fragments).filter_map { |fragment| [ statement.index(fragment), fragment, kind ] if statement.index(fragment) } }
              .sort_by(&:first)

    pieces = []
    position = 0
    marks.each do |start, fragment, kind|
      next if start < position # se superpone con otra parte ya marcada

      pieces << statement[position...start]
      pieces << part_mark(fragment, kind, labeled)
      pieces << tag.span(" (#{PART_LABELS.fetch(kind)})", class: "visually-hidden")
      position = start + fragment.length
    end
    pieces << statement[position..]
    safe_join(pieces)
  end

  # La respuesta en casillas talladas, como las del críptico de la portada. Son
  # decorativas (aria-hidden): la respuesta en texto está al lado, en la explicación.
  # Un espacio (respuesta de varias palabras) queda como hueco, igual que en una grilla.
  def answer_tiles(answer)
    tiles = answer.chars.map { |char| char.blank? ? tag.li(class: "howto-tiles__gap") : tag.li(char) }
    tag.ol(safe_join(tiles), class: "howto-tiles", aria: { hidden: true })
  end

  # El título de cada sección con su enumeración al lado, como el encabezado de la página
  # (shared/page_header): cada título se lee como la respuesta de un críptico.
  def howto_section_title(title, id:)
    tag.h2(id: id, class: "howto-section__title") do
      safe_join([ title, " ", tag.span(enumeration_for(title), class: "enumeration", aria: { hidden: true }) ])
    end
  end

  # «salon», «Salón» y « SALÓN »: cómo se comparan las respuestas, mostrado con la de un
  # ejemplo visible (con tilde si hay). Así nunca se escribe la de un críptico del juego:
  # si la cátedra agregara uno con esa respuesta, el ejemplo se oculta y acá se usa otro.
  def answer_spellings(examples)
    example = examples.find { |candidate| candidate.answer.match?(/[ÁÉÍÓÚ]/) } || examples.first
    return unless example

    word = example.answer
    "«#{TextNormalizer.letters(word)}», «#{word.capitalize}» y « #{word} »"
  end

  # «pezuna» no es «pezuña»: la Ñ con la respuesta de un ejemplo visible que la tenga.
  def enye_example(examples)
    example = examples.find { |candidate| candidate.answer.include?("Ñ") }
    return unless example

    word = example.answer.downcase
    "«#{word.tr("ñ", "n")}» no es «#{word}»"
  end

  # El renglón del tiempo en el ejemplo de puntaje: "la referencia es 180 segundos y
  # tardó 240: 180 ÷ 240 = 0,75" (o solo "= 1,00" si resolvió a tiempo).
  def time_factor_explanation(calculator)
    reference = calculator.difficulty.reference_seconds
    elapsed = calculator.elapsed_seconds.to_i
    text = "la referencia es #{reference} segundos"
    text += " y tardó #{elapsed}: #{reference} ÷ #{elapsed}" if elapsed > reference
    "#{text} = #{score_factor(calculator.time_factor)}"
  end

  # "0,75": los factores del puntaje con coma y dos decimales.
  def score_factor(value)
    number_with_precision(value.to_f, precision: 2)
  end

  # "200", "2", "2,5": puntos y multiplicadores sin ceros de más.
  def score_number(value)
    number_with_precision(value.to_f, precision: 2, strip_insignificant_zeros: true)
  end

  # Los factores de pistas y de racha, calculados por ScoreCalculator (no se repite la fórmula).
  def hints_factor_for(hints)
    sample_calculator(hints_used: hints).hints_factor
  end

  def streak_factor_for(days)
    sample_calculator(streak_days: days).streak_factor
  end

  # Cuántos días de racha hacen falta para el bonus máximo: (1,50 - 1) / 0,05 = 10.
  def streak_days_to_max
    ((ScoreCalculator::MAX_STREAK_FACTOR - 1) / ScoreCalculator::STREAK_BONUS_PER_DAY).to_i
  end

  private
    def part_mark(fragment, kind, labeled)
      mark = tag.mark(fragment, class: "howto-mark howto-mark--#{kind}")
      return mark unless labeled

      tag.span(class: "howto-part") do
        mark + tag.span(PART_LABELS.fetch(kind), class: "howto-part__label", aria: { hidden: true })
      end
    end

    def sample_calculator(hints_used: 0, streak_days: 0)
      ScoreCalculator.new(cryptic_type: nil, difficulty: nil, elapsed_seconds: 0, hints_used: hints_used, streak_days: streak_days)
    end
end
