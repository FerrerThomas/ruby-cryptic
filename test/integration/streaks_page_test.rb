require "test_helper"

# Página «Mi racha».
class StreaksPageTest < ActionDispatch::IntegrationTest
  test "sin jugador, primero elige nombre y después vuelve a Mi racha" do
    get streak_path
    assert_redirected_to new_player_path

    post player_path, params: { player: { name: "Lucía" } }
    assert_redirected_to streak_url
  end

  test "muestra la racha actual, la mejor y el bonus de hoy" do
    player = solved_now(players(:pedrito)) # resolvió uno recién: 1 día
    player.update!(best_streak_days: 6)
    sign_in_player player

    get streak_path

    assert_response :success
    assert_select ".streak-hero__digits", text: "1"
    assert_select ".streak-hero__unit", text: "día seguido"
    assert_select ".streak-hero__status", text: /Ya resolviste un críptico hoy: tu racha está a salvo/
    assert_select ".streak-hero__status", text: /también valen ×1,05/
    assert_select "a.btn-gem[href=?]", play_path, text: /Seguir jugando/
    assert_select ".streak-facts", text: /6 días/
    assert_select ".streak-facts", text: /×1,05/
    assert_select "nav.site-nav a.is-active[aria-current=page]", text: "Mi racha"
  end

  test "si resolvió ayer, la racha sigue viva y le avisa que hoy la puede perder" do
    player = players(:pedrito)
    player.update!(streak_days: 3, best_streak_days: 3, last_played_on: Date.current - 1)
    sign_in_player player

    get streak_path

    assert_select ".streak-hero__digits", text: "3"
    assert_select ".streak-hero__status", text: /para llegar a 4 días/
    assert_select ".streak-facts", text: /×1,20/, message: "si resuelve hoy lleva 4 días"
    assert_select "a.btn-gem[href=?]", play_path
  end

  test "si pasó un día sin resolver, la racha se cortó" do
    player = players(:pedrito)
    player.update!(streak_days: 5, best_streak_days: 5, last_played_on: Date.current - 3)
    sign_in_player player

    get streak_path

    assert_select ".streak-hero__digits", text: "0"
    assert_select ".streak-hero__status", text: /Tu racha se cortó/
    assert_select ".streak-facts", text: /5 días/
  end

  test "el calendario marca hoy y los días en que resolvió" do
    sign_in_player solved_now(players(:pedrito))

    get streak_path

    assert_select ".streak-calendar__days .streak-day", 7 * StreakCalendar::WEEKS
    assert_select ".streak-calendar__days .streak-day.is-today.is-played", 1
  end

  test "el historial muestra las partidas terminadas con su resultado y puntos" do
    sign_in_player players(:nandu) # resolvió MATE (80 puntos) y se rindió con CAMISA

    get streak_path

    assert_select ".streak-history__item", 2
    assert_select ".streak-history__result.is-solved", text: /Resuelto · 80 puntos/
    assert_select ".streak-history__result", text: /Te rendiste · 0 puntos/
  end

  test "sin partidas terminadas invita a jugar la primera" do
    sign_in_player players(:pedrito) # solo tiene una asignada, sin terminar

    get streak_path

    assert_select ".streak-history__empty a[href=?]", play_path
  end

  test "el historial va de la más reciente a la más vieja, con la fecha en que se jugó" do
    player = players(:pedrito)
    sign_in_player player
    old_day = Time.zone.local(2026, 11, 20, 18)
    new_day = Time.zone.local(2026, 11, 25, 18)
    player.games.create!(cryptic: cryptics(:camisa), status: :surrendered, started_at: new_day, points: 0)
    games(:pedrito_mate).update!(status: :solved, started_at: old_day, solved_at: old_day + 60, points: 100)

    get streak_path

    assert_select ".streak-history__date" do |dates|
      assert_equal [ "25 nov", "20 nov" ], dates.map { |date| date.text.strip.downcase }
    end
  end

  test "sin ningún críptico resuelto invita a empezar la primera racha" do
    sign_in_player players(:pedrito)

    get streak_path

    assert_select ".streak-hero__digits", text: "0"
    assert_select ".streak-hero__status", text: /Resolvé tu primer críptico/
    assert_select "a.btn-gem[href=?]", play_path, text: /Jugar/
  end

  test "el camino al bonus máximo se lee como una frase" do
    player = players(:pedrito)
    player.update!(streak_days: 3, best_streak_days: 3, last_played_on: Date.current - 1)
    sign_in_player player

    get streak_path

    assert_select ".streak-ladder[role=img][aria-label=?]", "3 de 10 días hacia el bonus máximo. Si resolvés un críptico hoy, llegás a 4."
    assert_select ".streak-ladder__step.is-done", 3
    assert_select ".streak-ladder__step.is-next", 1
  end

  private
    # Le da al jugador un críptico resuelto en este momento, con su racha. Así el test no
    # depende de la hora: a las 00:30, una partida de "hace una hora" ya sería de ayer.
    def solved_now(player)
      cryptic = cryptics(:camisa)
      player.games.where(cryptic: cryptic).destroy_all
      player.games.create!(cryptic: cryptic, status: :solved, started_at: 1.minute.ago, solved_at: Time.current, points: 100)
      StreakTracker.rebuild!(player)
      player
    end
end
