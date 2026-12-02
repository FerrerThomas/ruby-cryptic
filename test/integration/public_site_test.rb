require "test_helper"

# Layout y navegación del sitio público.
class PublicSiteTest < ActionDispatch::IntegrationTest
  # Las que se ven sin haber elegido nombre. Jugar y Mi racha piden jugador: se prueban
  # en games_controller_test y streaks_page_test.
  PAGES = {
    "/" => nil, # portada: ninguna sección marcada
    "/tabla" => "Tabla de posiciones",
    "/como-se-juega" => "Cómo se juega"
  }.freeze

  test "todas las páginas se ven sin iniciar sesión" do
    PAGES.each_key do |path|
      get path
      assert_response :success, "#{path} tendría que verse sin login"
    end
  end

  test "desde cualquier página está el menú con las cuatro secciones" do
    PAGES.each_key do |path|
      get path

      assert_select "nav.site-nav" do
        assert_select "a[href=?]", play_path, text: "Jugar"
        assert_select "a[href=?]", streak_path, text: "Mi racha"
        assert_select "a[href=?]", leaderboard_path, text: "Tabla de posiciones"
        assert_select "a[href=?]", instructions_path, text: "Cómo se juega"
      end
    end
  end

  test "el link de la página actual queda marcado" do
    PAGES.each do |path, label|
      get path

      if label
        assert_select "nav.site-nav a.is-active[aria-current=page]", count: 1, text: label
      else
        assert_select "nav.site-nav a.is-active", count: 0
      end
    end
  end

  test "la portada muestra el texto de bienvenida que edita el admin" do
    Setting.current.update!(welcome_text: "Hola, jugadores de prueba.")

    get root_path

    assert_select ".site-welcome", text: "Hola, jugadores de prueba."
  end

  test "el texto de bienvenida se muestra escapado: el HTML se ve como texto" do
    Setting.current.update!(welcome_text: "<b>Hola</b> <script>alert(1)</script>")

    get root_path

    assert_select ".site-welcome script", count: 0
    assert_select ".site-welcome b", count: 0
    assert_select ".site-welcome", text: "<b>Hola</b> <script>alert(1)</script>"
  end

  test "el texto de bienvenida respeta los párrafos" do
    Setting.current.update!(welcome_text: "Primer párrafo.\n\nSegundo párrafo.")

    get root_path

    assert_select ".site-welcome p", count: 2
  end

  test "el layout tiene el botón de tema oscuro y aplica el tema guardado antes de pintar" do
    get root_path

    assert_select "button[data-controller=theme][data-action='theme#toggle'][aria-label='Tema oscuro'][aria-pressed]"
    assert_select "head script", text: /localStorage\.getItem\("theme"\)/
  end

  test "la interfaz está en español y se adapta al celular" do
    get root_path

    assert_select "html[lang=es]"
    assert_select "meta[name=viewport][content*='width=device-width']"
  end

  test "el login del backend no muestra el menú del sitio público ni usa el tema" do
    get new_session_path

    assert_response :success
    assert_select "nav.site-nav", count: 0
    assert_select "button[data-controller=theme]", count: 0
    assert_select "head script", text: /localStorage/, count: 0
  end

  test "el backend no usa el menú ni el tema del sitio público" do
    sign_in_as users(:one)

    get admin_root_path

    assert_response :success
    assert_select "nav.site-nav", count: 0
    assert_select "head script", text: /localStorage/, count: 0
  end

  test "la portada lleva a jugar y ya no dice que es próximamente" do
    get root_path

    assert_select ".home__actions a.btn-gem[href=?]", play_path, text: /Jugar/
    assert_select ".home__actions a[href=?]", instructions_path
    assert_select ".coming-soon", 0
    assert_no_match "Próximamente", response.body
  end
end
