# Rachas: días seguidos (hora Argentina, Date.current) en los que el jugador resolvió
# al menos un críptico. Se cuentan incluyendo hoy, y si pasa un día sin resolver
# ninguno, la racha se pierde. Rendirse no cuenta: la racha se actualiza al acertar
# (enunciado, «Partida», paso 6), igual que la calculan los seeds.
#
# En el jugador se guardan streak_days (la racha que termina en last_played_on),
# best_streak_days y last_played_on. La racha que se ve hoy es Player#current_streak.
#
#   StreakTracker.days_if_played(player)            # => 4: si resuelve hoy, cuántos días lleva contando hoy
#   StreakTracker.record!(player, on: solved_on)    # => 4: al acertar, guarda la racha y la devuelve (para el puntaje)
#   StreakTracker.rebuild!(player)                  # recalcula todo desde sus partidas resueltas (seeds)
class StreakTracker
  # Todos los crípticos resueltos el mismo día tienen el mismo bonus: el primero del
  # día suma un día a la racha y los siguientes la dejan igual.
  def self.days_if_played(player, on: Date.current)
    case player.last_played_on
    when on then player.streak_days               # ya resolvió uno ese día
    when on.yesterday then player.streak_days + 1 # resolvió ayer: la racha sigue
    else 1                                         # nunca resolvió o cortó: arranca de nuevo
    end
  end

  # with_lock: si el mismo jugador resuelve dos crípticos a la vez, uno espera al otro
  # y el segundo lee la racha ya actualizada (en SQLite lo garantiza la transacción,
  # que Rails abre con BEGIN IMMEDIATE).
  def self.record!(player, on: Date.current)
    player.with_lock do
      # Un día anterior al último registrado (dos respuestas justo a la medianoche que
      # llegan al revés) ya está contado en la racha: no la toca.
      return player.streak_days if player.last_played_on && on < player.last_played_on

      days = days_if_played(player, on: on)
      player.update!(streak_days: days, last_played_on: on, best_streak_days: [ player.best_streak_days, days ].max)
      days
    end
  end

  # Recorre los días en que resolvió alguno, en orden, contando tramos de días seguidos.
  def self.rebuild!(player)
    days = player.solved_days.sort
    best = run = 0

    days.each_with_index do |day, index|
      run = index.positive? && days[index - 1] == day.yesterday ? run + 1 : 1
      best = [ best, run ].max
    end

    player.update!(streak_days: run, best_streak_days: best, last_played_on: days.last)
  end
end
