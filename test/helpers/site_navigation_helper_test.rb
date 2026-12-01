require "test_helper"

# El caso sin controller: (marcado por la página actual) lo prueba test/integration/public_site_test.rb.
class SiteNavigationHelperTest < ActionView::TestCase
  test "con controller: queda marcado en cualquier página de ese controlador" do
    simulate_controller "games"

    link = Nokogiri::HTML.fragment(site_nav_link("Jugar", "/jugar", icon: "puzzle", controller: "games")).at("a")

    assert_includes link["class"], "is-active"
    assert_equal "page", link["aria-current"]
  end

  test "con controller: no queda marcado en las páginas de otro controlador" do
    simulate_controller "streaks"

    link = Nokogiri::HTML.fragment(site_nav_link("Jugar", "/jugar", icon: "puzzle", controller: "games")).at("a")

    assert_not_includes link["class"], "is-active"
    assert_nil link["aria-current"]
  end

  private
    def simulate_controller(path)
      controller.define_singleton_method(:controller_path) { path }
    end
end
