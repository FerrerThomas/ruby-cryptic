# Texto para compartir el resultado del críptico del día por WhatsApp (#28),
# SIN revelar la respuesta: muestra el enunciado, cómo le fue y los puntos.
#
#   text = daily_share_text(game, url: root_url)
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

  def daily_share_text(game, url:)
    return unless game.finished?

    lines = [
      "Rubípticos · Críptico del día #{l(game.started_at.to_date, format: "%d/%m/%Y")}",
      "«#{game.cryptic}»"
    ]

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

  # Link que abre WhatsApp (en el celular o en la web) con el texto ya escrito.
  # El texto va «escapado» para URL: espacios, saltos de línea y emojis como %20, %0A, ...
  def whatsapp_share_url(text)
    "https://wa.me/?text=#{ERB::Util.url_encode(text)}"
  end
end
