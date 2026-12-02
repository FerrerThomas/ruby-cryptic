# pluralize lleva el plural explícito: Rails solo trae reglas de plural en inglés
# (en español devolvería "2 día").
module StreaksHelper
  # En qué está la racha hoy. La vista lo usa para dibujar el número (casilla llena si
  # la racha está viva, vacía si no) y streak_status para elegir el mensaje.
  def streak_state(player, today = Date.current)
    if player.played_today?(today) then :played
    elsif player.current_streak(today).positive? then :alive
    elsif player.last_played_on then :broken
    else :new
    end
  end

  # Qué le conviene hacer hoy según cómo está su racha.
  def streak_status(player, today = Date.current)
    streak = player.current_streak(today)

    case streak_state(player, today)
    when :played
      "Ya resolviste un críptico hoy: tu racha está a salvo. Los que resuelvas hoy también valen " \
        "#{streak_bonus_today(player, today)}, y mañana podés llegar a #{pluralize(streak + 1, "día", plural: "días")}."
    when :alive
      "Resolvé un críptico hoy para llegar a #{pluralize(streak + 1, "día", plural: "días")}. Si hoy no resolvés ninguno, la racha se corta."
    when :broken
      "Tu racha se cortó. Resolvé un críptico hoy para empezar otra."
    else
      "Resolvé tu primer críptico para empezar una racha."
    end
  end

  # El factor de racha de los crípticos que resuelva hoy: "×1,20". Usa las mismas
  # reglas que el puntaje (StreakTracker y ScoreCalculator), no una cuenta aparte.
  def streak_bonus_today(player, today = Date.current)
    factor = ScoreCalculator.streak_factor_for(StreakTracker.days_if_played(player, on: today))
    "×#{number_with_precision(factor.to_f, precision: 2)}"
  end

  # Las casillas del camino al bonus máximo, una por día: :done los días que ya lleva,
  # :next el que sumaría si resuelve hoy y :empty los que faltan. Cuántas son sale de
  # las constantes del puntaje ((1,50 - 1) / 0,05 = 10): si cambia la regla, cambia el dibujo.
  def streak_bonus_steps(player, today = Date.current)
    total = ((ScoreCalculator::MAX_STREAK_FACTOR - 1) / ScoreCalculator::STREAK_BONUS_PER_DAY).to_i
    done = player.current_streak(today)
    next_day = StreakTracker.days_if_played(player, on: today)

    (1..total).map do |day|
      if day <= done then :done
      elsif day == next_day then :next
      else :empty
      end
    end
  end

  # Lo mismo que muestran las casillas, en una frase para los lectores de pantalla.
  def streak_bonus_steps_label(steps)
    done = steps.count(:done)
    return "Ya tenés el bonus máximo: #{steps.size} días o más." if done == steps.size

    label = "#{done} de #{steps.size} días hacia el bonus máximo"
    label += ". Si resolvés un críptico hoy, llegás a #{done + 1}" if steps.include?(:next)
    "#{label}."
  end

  # El número chico de la esquina de cada casilla del calendario, como en los
  # crucigramas. La primera casilla y cada día 1 llevan el mes, para ubicarse.
  def streak_day_number(day, first: false)
    first || day.date.day == 1 ? l(day.date, format: "%-d %b") : day.date.day.to_s
  end

  # Para lectores de pantalla y el tooltip de cada casilla del calendario.
  def streak_day_label(day)
    state = if day.future then "todavía no llegó"
    elsif day.played then "resolviste al menos un críptico"
    else "no resolviste ninguno"
    end
    "#{l(day.date, format: "%A %-d de %B")}#{" (hoy)" if day.today}: #{state}"
  end
end
