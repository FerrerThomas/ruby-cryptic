require "test_helper"

# Página «Tabla de posiciones».
class LeaderboardPageTest < ActionDispatch::IntegrationTest
  test "es pública y abre en «Esta semana», con las tres pestañas" do
    get leaderboard_path

    assert_response :success
    assert_select ".leaderboard-tabs a", 3
    assert_select ".leaderboard-tabs a.is-active[aria-current=page]", text: "Esta semana"
    assert_select ".leaderboard-tabs a[href=?]", leaderboard_path(tab: "historico"), text: "Histórico"
    assert_select ".leaderboard-tabs a[href=?]", leaderboard_path(tab: "rachas"), text: "Mejores rachas"
  end

  test "tiene las columnas que pide el enunciado" do
    get leaderboard_path(tab: "historico")

    headers = css_select(".leaderboard thead th").map { |th| th.text.strip }
    assert_equal [ "Posición", "Nombre", "Puntos", "Resueltos", "Tiempo promedio", "Sin pistas", "Racha actual", "Mejor racha" ], headers
    assert_select ".leaderboard tbody tr", 1 # Ñandú: resolvió MATE en 40 s con 1 pista (fixtures)
    assert_select ".leaderboard tbody tr td", text: "0:40"
    assert_select ".leaderboard tbody .leaderboard-badge", text: /Mejor racha: 1 día/
  end

  test "el filtro por dificultad está en las pestañas de puntos y no en la de rachas" do
    get leaderboard_path(tab: "historico")
    assert_select ".leaderboard-filter a[href=?]", leaderboard_path(tab: "historico", difficulty: "medio"), text: "Medio"

    get leaderboard_path(tab: "rachas")
    assert_select ".leaderboard-filter", 0
  end

  test "filtrar por dificultad deja afuera a quien no resolvió de esa dificultad" do
    get leaderboard_path(tab: "historico", difficulty: "medio") # MATE es fácil

    assert_select ".leaderboard", 0
    assert_select ".leaderboard-empty", text: /dificultad medio/
  end

  test "el jugador actual aparece resaltado" do
    sign_in_player players(:nandu)

    get leaderboard_path(tab: "historico")

    assert_select "tr.is-mine[aria-current=true] th", text: /Ñandú\s+\(vos\)/
  end

  test "si el jugador actual no está entre los primeros 20, su posición va al pie" do
    20.times do |number|
      player = Player.create!(name: format("Jugador%02d", number))
      player.games.create!(cryptic: cryptics(:mate), status: :solved, started_at: 2.hours.ago, solved_at: 2.hours.ago + 30, points: 500)
    end
    sign_in_player players(:nandu) # 80 puntos: queda 21.º

    get leaderboard_path(tab: "historico")

    assert_select ".leaderboard > tbody:not(.leaderboard__mine) tr", 20
    assert_select ".leaderboard__mine tr.is-mine .leaderboard__position", text: "21"
  end

  test "los bloqueados no aparecen" do
    players(:ofensivo).games.create!(cryptic: cryptics(:mate), status: :solved, started_at: 2.hours.ago, solved_at: 2.hours.ago + 30, points: 900)

    get leaderboard_path(tab: "historico")

    assert_no_match "NombreFeo", response.body
  end

  test "sin partidas resueltas muestra un aviso en lugar de la tabla" do
    Game.delete_all

    get leaderboard_path

    assert_select ".leaderboard", 0
    assert_select ".leaderboard-empty", text: /Todavía nadie resolvió un críptico esta semana/
  end
end
