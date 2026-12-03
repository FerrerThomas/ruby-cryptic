require "test_helper"

class GamesHelperTest < ActionView::TestCase
  test "clock_time: minutos y segundos, y horas si hace falta" do
    assert_equal "0:00", clock_time(0)
    assert_equal "0:42", clock_time(42)
    assert_equal "2:05", clock_time(125)
    assert_equal "1:00:00", clock_time(3600)
    assert_equal "1:02:05", clock_time(3725)
  end

  test "clock_time redondea para abajo" do
    assert_equal "0:59", clock_time(59.9)
  end
end
