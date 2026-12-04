# Datos de prueba para evaluar el sistema. Se cargan con `bin/rails db:seed`
# (o junto con la base con `bin/rails db:setup`).
#
# Tiene que ser idempotente: se puede correr varias veces sin duplicar datos.
# Cada tarea agrega su sección (crípticos, jugadores, partidas, etc.).

# --- Usuarios del backend (#2) ---
# Las credenciales están en el README. Si el usuario ya existe no se toca,
# así no se pisa una contraseña que alguien haya cambiado.
puts "Creando usuarios del backend..."

[
  { email_address: "admin@rubipticos.test", password: "admin1234", role: "admin" },
  { email_address: "editor@rubipticos.test", password: "editor1234", role: "score_editor" }
].each do |attrs|
  User.find_or_create_by!(email_address: attrs[:email_address]) do |user|
    user.password = attrs[:password]
    user.role = attrs[:role]
  end
end

# --- Configuración del juego (#5) ---
# Tipos y dificultades que reconoce el sistema (las claves son las de la API).
# Valores iniciales del enunciado: 100 puntos por tipo, multiplicadores 1, 2 y 3.
# Si la fila ya existe no se toca, así no se pisan valores editados desde el backend.
# Tiene que ir ANTES de cargar los crípticos, que referencian tipos y dificultades.
puts "Creando tipos de críptico y dificultades..."

{
  "anagrama" => "Anagrama",
  "oculta" => "Oculta",
  "charada" => "Charada",
  "contenedor" => "Contenedor",
  "inversion" => "Inversión",
  "supresion" => "Supresión",
  "homofono" => "Homófono",
  "doble_definicion" => "Doble definición",
  "iniciales" => "Iniciales",
  "finales" => "Finales",
  "sustitucion" => "Sustitución",
  "simbolos" => "Símbolos",
  "combinada" => "Combinada"
}.each do |key, name|
  CrypticType.find_or_create_by!(key: key) do |type|
    type.name = name
    type.points = 100
  end
end

[
  { key: "facil", name: "Fácil", multiplier: 1, reference_seconds: 60 },
  { key: "medio", name: "Medio", multiplier: 2, reference_seconds: 180 },
  { key: "avanzado", name: "Avanzado", multiplier: 3, reference_seconds: 300 }
].each.with_index(1) do |attrs, position|
  Difficulty.find_or_create_by!(key: attrs[:key]) do |difficulty|
    difficulty.assign_attributes(attrs.except(:key).merge(position: position))
  end
end

# URL de la fuente de crípticos y texto de bienvenida (valores por defecto en Setting).
Setting.current

# --- Catálogo de crípticos (#7) ---
# Se usa el MISMO sincronizador que el botón «Sincronizar ahora» del backend:
# trae el catálogo de la URL configurada (Setting), lo valida y lo guarda.
# Va DESPUÉS de los tipos, las dificultades y la configuración, que necesita.
#
# Es idempotente: si se vuelve a correr con la misma versión del catálogo,
# el sincronizador responde «Sin cambios» y no toca nada.
# Si no hay conexión no se corta el db:setup: se avisa y se puede reintentar.
puts "Sincronizando el catálogo de crípticos desde #{Setting.current.cryptics_source_url}..."

synchronization = CrypticSynchronizer.call
puts "  #{synchronization.summary}"
synchronization.rejections.each do |rejection|
  puts "  - Rechazado #{rejection['id']}: #{rejection['reason']}"
end

if synchronization.failed?
  warn <<~MESSAGE
    ¡Atención! No se pudo cargar el catálogo de crípticos, así que todavía no se puede jugar.
    Revisá la conexión y volvé a correr `bin/rails db:seed`, o entrá como admin y usá «Sincronizar ahora».
  MESSAGE
end

puts "Listo: #{Cryptic.active.count} crípticos activos para jugar."

# --- Jugadores y partidas de ejemplo (#7) ---
# Para evaluar el sistema sin tener que jugar a mano: jugadores con partidas de los
# últimos días (resueltas, rendidas, una en curso y una sin empezar), así el ranking,
# las rachas y las estadísticas de crípticos tienen datos.
#
# - Los «azares» (qué críptico, cuánto tardó, cuántas pistas) salen de Random.new(n)
#   con una semilla fija: db:setup genera SIEMPRE los mismos datos.
# - Los puntos se calculan con el mismo ScoreCalculator que usa el juego.
# - Idempotente: si el jugador ya tiene partidas, no se le agregan más.
puts "Creando jugadores y partidas de ejemplo..."

sample_players = [
  # days_ago: los días en que jugó (10 = hace diez días, 0 = hoy), uno por día.
  # skill: probabilidad de resolver cada críptico (si no, se rinde).
  { name: "Ana_Cripto", skill: 0.9, days_ago: [ 9, 8, 7, 6, 5, 4, 3, 2, 1, 0 ] }, # racha larga
  { name: "Bruno",      skill: 0.7, days_ago: [ 6, 5, 4, 1, 0 ] },
  { name: "Caro",       skill: 0.5, days_ago: [ 3, 2, 1 ], extra: :in_progress }, # está jugando ahora
  { name: "Dani",       skill: 0.6, days_ago: [ 10, 7, 2 ] },                     # juega salteado
  { name: "Eli",        skill: 0.3, days_ago: [ 1, 0 ], extra: :pending },        # le asignaron uno y no apretó Jugar
  { name: "Troll99",    skill: 0.8, days_ago: [ 2, 1 ], blocked: true }           # bloqueado: no sale en el ranking
]

playable = Cryptic.active.includes(:cryptic_type, :difficulty).order(:source_id).to_a

if playable.empty?
  warn "No hay crípticos activos: no se crean partidas de ejemplo."
else
  sample_players.each.with_index(1) do |profile, seed|
    player = Player.find_or_create_by!(name: profile[:name])
    # block! también guarda el nombre en blocked_names, como cuando bloquea el admin.
    player.block! if profile[:blocked] && !player.blocked?
    next if player.games.exists?

    random = Random.new(seed)
    cryptics = playable.shuffle(random: random) # cada críptico una sola vez por jugador
    streak = 0
    last_solved_day = nil

    profile[:days_ago].zip(cryptics).each do |days_ago, cryptic|
      break unless cryptic # hay menos crípticos que días

      elapsed = (cryptic.difficulty.reference_seconds * random.rand(0.3..2.5)).round
      started_at = if days_ago.zero?
        Time.current - elapsed - 10.minutes
      else
        days_ago.days.ago.change(hour: random.rand(9..21), min: random.rand(0..59))
      end

      if random.rand < profile[:skill]
        # Racha: días seguidos con algún críptico resuelto, contando este.
        streak = last_solved_day == days_ago + 1 ? streak + 1 : 1
        last_solved_day = days_ago
        hints = random.rand(0..2)
        points = ScoreCalculator.call(cryptic_type: cryptic.cryptic_type, difficulty: cryptic.difficulty,
                                      elapsed_seconds: elapsed, hints_used: hints, streak_days: streak)

        player.games.create!(cryptic: cryptic, status: :solved, started_at: started_at, solved_at: started_at + elapsed,
                             attempts_count: random.rand(1..3), hints_used: hints, points: points)
      else
        player.games.create!(cryptic: cryptic, status: :surrendered, started_at: started_at,
                             attempts_count: random.rand(2..5), hints_used: random.rand(1..4), points: 0)
      end
    end

    next_cryptic = cryptics[profile[:days_ago].size]
    case profile[:extra]
    when :in_progress
      player.games.create!(cryptic: next_cryptic, status: :in_progress, started_at: 2.minutes.ago) if next_cryptic
    when :pending
      player.games.create!(cryptic: next_cryptic, status: :pending) if next_cryptic
    end
  end

  # La racha de cada jugador sale de sus partidas resueltas (#17). Se recalcula para
  # todos, así correr los seeds de nuevo la deja al día.
  Player.find_each { |player| StreakTracker.rebuild!(player) }

  puts "  #{Player.count} jugadores y #{Game.count} partidas " \
       "(#{Game.solved.count} resueltas, #{Game.surrendered.count} rendidas, #{Game.unfinished.count} sin terminar)."
end
