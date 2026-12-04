# Texto para compartir el resultado de una partida por WhatsApp (#28 y #29),
# SIN revelar la respuesta: muestra el enunciado, cómo le fue y los puntos.
#
#   text = game_share_text(game, url: play_url)   # cualquier partida terminada (#29)
#   text = daily_share_text(game, url: root_url)  # siempre con el título del día (#28)
#   link_to "Compartir por WhatsApp", whatsapp_share_url(text), target: "_blank"
#
# Ejemplo:
#   Rubípticos · Críptico del día 02/12/2026
#   «La cama tejida esconde la infusión argentina (4)»
#   ✅ Resuelto en 1 min 24 s
#   Intentos: ❌❌✅
#   Pistas: 💡
#   +288 puntos
#   ¿Te animás? http://...
module DailyCrypticHelper
  include CrypticStatsHelper # format_duration

  # Cualquier partida terminada (#29). El título dice si era el críptico del día
  # (que vale el doble) o, si no, su dificultad: «Rubípticos · Críptico fácil».
  def game_share_text(game, url:)
    return unless game.finished?

    title = game.daily? ? daily_share_title(game) : "Rubípticos · Críptico #{game.cryptic.difficulty.name.downcase}"
    share_text_lines(game, title, url)
  end

  def daily_share_text(game, url:)
    return unless game.finished?

    share_text_lines(game, daily_share_title(game), url)
  end

  # Link que abre WhatsApp (en el celular o en la web) con el texto ya escrito.
  # El texto va «escapado» para URL: espacios, saltos de línea y emojis como %20, %0A, ...
  def whatsapp_share_url(text)
    "https://wa.me/?text=#{ERB::Util.url_encode(text)}"
  end

  private
    def daily_share_title(game)
      "Rubípticos · Críptico del día #{l(game.started_at.to_date, format: "%d/%m/%Y")}"
    end

    def share_text_lines(game, title, url)
      lines = [ title, "«#{game.cryptic}»" ]

      if game.solved?
        lines << "✅ Resuelto en #{format_duration(game.elapsed_seconds.round)}"
        lines << "Intentos: #{'❌' * (game.attempts_count - 1)}✅"
      elsif game.out_of_attempts?
        lines << "❌❌❌❌❌ Sin intentos"
      else
        lines << "🏳️ Me rendí después de #{pluralize(game.attempts_count, "intento", plural: "intentos")}"
      end

      lines << (game.hints_used.zero? ? "Sin pistas" : "Pistas: #{'💡' * game.hints_used}")
      lines << "+#{game.points} puntos" if game.solved?
      lines << "¿Te animás? #{url}"
      lines.join("\n")
    end
end
