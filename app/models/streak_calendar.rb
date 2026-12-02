# Calendario de «Mi racha»: las últimas semanas, de lunes a domingo, marcando los días
# en que el jugador resolvió al menos un críptico. Es un objeto Ruby común: no tiene
# tabla, solo arma los datos para la vista (así la cuenta no queda en el controlador
# ni en el ERB).
#
#   calendar = StreakCalendar.new(player, today: Date.current)
#   calendar.weeks       # => 5 semanas de 7 días
#   calendar.weeks.last.first.played  # => true si resolvió alguno ese lunes
class StreakCalendar
  WEEKS = 5

  Day = Data.define(:date, :played, :today, :future)

  attr_reader :first_day, :last_day

  def initialize(player, today: Date.current, weeks: WEEKS)
    @player = player
    @today = today
    @first_day = today.beginning_of_week - (weeks - 1).weeks
    @last_day = today.end_of_week
  end

  def weeks
    played = @player.solved_days(since: first_day)

    (first_day..last_day).map do |date|
      Day.new(date: date, played: played.include?(date), today: date == @today, future: date > @today)
    end.each_slice(7).to_a
  end
end
