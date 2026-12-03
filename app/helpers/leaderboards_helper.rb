module LeaderboardsHelper
  # El tiempo promedio como en un cronómetro: "2:55", o "1:02:05" si pasa la hora.
  def leaderboard_duration(seconds)
    hours, rest = seconds.divmod(3600)
    minutes, secs = rest.divmod(60)
    hours.positive? ? format("%d:%02d:%02d", hours, minutes, secs) : format("%d:%02d", minutes, secs)
  end

  # La insignia de la racha más alta: el número de días en una casilla tallada, con su
  # texto completo para los lectores de pantalla y el tooltip.
  def best_streak_badge(days)
    label = "Mejor racha: #{pluralize(days, "día", plural: "días")}"
    tag.span(class: "leaderboard-badge", title: label) do
      safe_join([ tag.span(days, aria: { hidden: true }), tag.span(label, class: "visually-hidden") ])
    end
  end

  # Link a una pestaña o a un filtro de dificultad, marcado si es el que se está viendo.
  # Al cambiar de pestaña se conserva la dificultad (la de rachas la ignora).
  def leaderboard_link(label, tab:, difficulty: nil, active:)
    link_to label, leaderboard_path(tab: tab, difficulty: difficulty&.key),
            class: class_names("leaderboard-link", "is-active": active), aria: { current: (active ? "page" : nil) }
  end
end
