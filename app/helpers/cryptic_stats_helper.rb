module CrypticStatsHelper
  # 45 → "45 s", 84 → "1 min 24 s", 120 → "2 min". nil → "—".
  def format_duration(seconds)
    return "—" if seconds.nil?

    minutes, rest = seconds.divmod(60)
    return "#{rest} s" if minutes.zero?

    rest.zero? ? "#{minutes} min" : "#{minutes} min #{rest} s"
  end

  # 75 → "75 %". nil (ninguna partida terminada) → "—".
  def format_percentage(value)
    value.nil? ? "—" : "#{value} %"
  end
end
