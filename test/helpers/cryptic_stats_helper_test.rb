require "test_helper"

class CrypticStatsHelperTest < ActionView::TestCase
  test "format_duration" do
    assert_equal "45 s", format_duration(45)
    assert_equal "1 min 24 s", format_duration(84)
    assert_equal "2 min", format_duration(120)
    assert_equal "—", format_duration(nil)
  end

  test "format_percentage" do
    assert_equal "75 %", format_percentage(75)
    assert_equal "0 %", format_percentage(0)
    assert_equal "—", format_percentage(nil)
  end
end
