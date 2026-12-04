require "test_helper"

# Corre db/seeds.rb tal cual lo corre `bin/rails db:setup`, con la API simulada por WebMock.
class SeedsTest < ActiveSupport::TestCase
  setup do
    # Base sin jugadores, partidas ni crípticos, como recién creada.
    # Primero las partidas y los nombres bloqueados: apuntan a jugadores y crípticos (foreign keys).
    Game.delete_all
    BlockedName.delete_all
    Player.delete_all
    Cryptic.delete_all
    @catalog = file_fixture("cryptics.json").read
  end

  def stub_source
    stub_request(:get, Setting.current.cryptics_source_url)
      .to_return(status: 200, body: @catalog, headers: { "Content-Type" => "application/json" })
  end

  # Devuelve lo que imprimió (stdout + stderr) para poder revisarlo.
  def load_seeds
    out, err = capture_io { Rails.application.load_seed }
    out + err
  end

  test "deja el sistema listo para jugar: admin, configuración y catálogo sincronizado" do
    stub_source

    output = load_seeds

    assert User.find_by!(email_address: "admin@rubipticos.test").admin?
    assert User.find_by!(email_address: "editor@rubipticos.test").score_editor?
    assert_equal 13, CrypticType.count
    assert_equal 3, Difficulty.count
    assert Setting.exists?

    assert_equal 42, Cryptic.active.count
    sync = Synchronization.last
    assert sync.success?
    assert_nil sync.user, "la hizo el sistema, no un admin"
    assert_match "42 creados", output
  end

  test "crea jugadores con partidas de ejemplo válidas y con los puntos del ScoreCalculator" do
    stub_source

    load_seeds

    assert_equal 6, Player.count
    assert Player.find_by!(name: "Troll99").blocked?, "uno bloqueado, para probar que no sale en el ranking"
    assert BlockedName.include?("Troll99"), "su nombre queda bloqueado"
    assert Game.solved.exists?
    assert Game.surrendered.exists?
    assert Game.in_progress.exists?
    assert Game.pending.exists?
    assert Game.where(started_at: Time.current.all_day).exists?, "hay partidas de hoy"
    assert Game.where(started_at: ..3.days.ago).exists?, "y de días anteriores (para las rachas)"
    assert Game.all.all?(&:valid?)

    # Los puntos guardados son los que calcula el juego.
    game = Game.solved.first
    expected = ScoreCalculator.new(cryptic_type: game.cryptic.cryptic_type, difficulty: game.cryptic.difficulty,
                                   elapsed_seconds: game.elapsed_seconds, hints_used: game.hints_used, streak_days: 1)
    assert_operator game.points, :>=, expected.points
  end

  test "genera siempre los mismos datos de ejemplo" do
    stub_source
    load_seeds
    first_run = Game.order(:id).map { |game| [ game.player.name, game.cryptic.source_id, game.status, game.points ] }

    Game.delete_all
    BlockedName.delete_all
    Player.delete_all
    load_seeds
    second_run = Game.order(:id).map { |game| [ game.player.name, game.cryptic.source_id, game.status, game.points ] }

    assert_equal first_run, second_run
  end

  test "es idempotente: correrlo dos veces no duplica nada" do
    stub_source
    load_seeds

    assert_no_difference [ "User.count", "CrypticType.count", "Difficulty.count", "Cryptic.count", "Player.count", "Game.count" ] do
      load_seeds
    end
    assert Synchronization.last.unchanged?
  end

  test "sin conexión no corta el setup: carga lo demás y avisa" do
    stub_request(:get, Setting.current.cryptics_source_url).to_timeout

    output = assert_nothing_raised { load_seeds }

    assert User.exists?(email_address: "admin@rubipticos.test")
    assert_equal 0, Cryptic.count
    assert_equal 0, Game.count, "sin crípticos no hay partidas de ejemplo"
    assert Synchronization.last.failed?
    assert_match "No se pudo cargar el catálogo", output
  end
end
