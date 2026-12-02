require "test_helper"

class StreakCalendarTest < ActiveSupport::TestCase
  setup do
    @player = Player.create!(name: "Calendario")
    @today = Date.new(2026, 12, 10) # jueves
  end

  test "son semanas completas de lunes a domingo que terminan en la semana de hoy" do
    weeks = StreakCalendar.new(@player, today: @today).weeks

    assert_equal StreakCalendar::WEEKS, weeks.size
    assert(weeks.all? { |week| week.size == 7 })
    assert_predicate weeks.first.first.date, :monday?
    assert_equal Date.new(2026, 12, 13), weeks.last.last.date
  end

  test "marca hoy, los días futuros y los días en que resolvió" do
    @player.games.create!(cryptic: cryptics(:mate), status: :solved,
                          started_at: Time.zone.local(2026, 12, 8, 20), solved_at: Time.zone.local(2026, 12, 8, 20, 5), points: 100)

    days = StreakCalendar.new(@player, today: @today).weeks.flatten.index_by(&:date)

    assert days[Date.new(2026, 12, 8)].played
    assert_not days[Date.new(2026, 12, 9)].played
    assert days[@today].today
    assert days[Date.new(2026, 12, 11)].future
    assert_not days[@today].future
  end
end
