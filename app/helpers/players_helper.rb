module PlayersHelper
  # Casillas del nombre en players/_form, como la respuesta de un críptico: una casilla
  # por caracter, un hueco entre palabras y casillas vacías hasta llegar al mínimo.
  # player_name_controller.js hace lo mismo en el navegador mientras se escribe.
  #
  #   player_name_tiles("Ana")  # => <div class="player-tiles" ...><span ...>A</span>...</div>
  def player_name_tiles(name)
    words = name_words(name)
    letters = words.sum(&:size)
    min = Player::NAME_LENGTH.min

    tiles = words.each_with_index.flat_map do |word, index|
      gap = index.zero? ? [] : [ tag.span(class: "player-tiles__gap") ]
      gap + word.map { |char| tag.span(char.upcase, class: "player-tiles__tile is-filled") }
    end
    tiles += Array.new([ min - letters, 0 ].max) { tag.span(class: "player-tiles__tile") }

    # --tiles: cuántas casillas hay que hacer entrar en el renglón (un hueco vale media).
    size = [ letters, min ].max + [ words.size - 1, 0 ].max * 0.5
    tag.div(safe_join(tiles), class: "player-tiles", style: "--tiles: #{size}", data: { player_name_target: "tiles" })
  end

  # "(5, 5)" para "Ñandú Veloz". Cuenta todos los caracteres de cada palabra (también
  # números y "_"), para que coincida con las casillas. nil si todavía no hay nombre.
  def player_name_enumeration(name)
    words = name_words(name)
    "(#{words.map(&:size).join(", ")})" if words.any?
  end

  private
    # NFC: que "ú" sea un solo caracter aunque llegue como u + tilde.
    def name_words(name)
      name.to_s.unicode_normalize(:nfc).split.map(&:chars)
    end
end
