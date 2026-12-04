# Cripticolandia

Trabajo Final Integrador de TTPS opción Ruby (cursada 2026): **Rubípticos**, un sitio para jugar a crípticos en español, hecho con Ruby on Rails.

- **Sitio público**: jugar, rachas, tabla de posiciones y cómo se juega.
- **Backend de administración** (`/admin`): configuración del juego, catálogo de crípticos, jugadores y usuarios.
- **Integración**: el catálogo se sincroniza desde la [API de la cátedra](https://github.com/ecorrons/cryptics-api).

El enunciado y la presentación de la cátedra están en [`Docs/`](Docs/). El seguimiento de tareas está en el [tablero del proyecto](https://github.com/users/FerrerThomas/projects/1).

## Requisitos técnicos

| Herramienta | Versión |
|---|---|
| Ruby | 3.4.13 o superior (en Windows: [RubyInstaller](https://rubyinstaller.org/) **con DevKit**) |
| Rails | 8.1 |
| Node.js | 20 o 22 |
| Yarn | 1.x (`npm install -g yarn`) |
| Base de datos | SQLite (viene con Rails, no hay que instalar nada) |

## Cómo levantar el proyecto

### Windows

```powershell
git clone https://github.com/FerrerThomas/ruby-cryptic.git
cd ruby-cryptic
bundle install
yarn install
ruby bin/rails db:setup
```

Para desarrollar hacen falta dos terminales:

```powershell
# Terminal 1: recompila el CSS de Bootstrap cuando cambia
yarn watch:css

# Terminal 2: el servidor
ruby bin/rails server
```

Abrir http://localhost:3000.

> En PowerShell los scripts de `bin/` se corren anteponiendo `ruby` (por ejemplo `ruby bin/rails console`).
> `bin/dev` es un script de shell y no funciona en PowerShell; por eso se usan las dos terminales.

### Linux / macOS

```bash
git clone https://github.com/FerrerThomas/ruby-cryptic.git
cd ruby-cryptic
bundle install
yarn install
bin/rails db:setup
bin/dev
```

Abrir http://localhost:3000.

### Comandos útiles

| Comando | Para qué |
|---|---|
| `bin/rails db:migrate` | Aplica migraciones pendientes |
| `bin/rails db:setup` | Crea la base, carga el esquema y los seeds (incluye sincronizar el catálogo: necesita internet) |
| `bin/rails db:seed` | Vuelve a correr los seeds sin borrar nada (sirve para reintentar la sincronización) |
| `bin/rails console` | Probar modelos y consultas |
| `bin/rails routes` | Ver las rutas |
| `bin/rails test` | Correr los tests |
| `yarn build:css` | Compilar el CSS una vez |

## Credenciales de prueba

`bin/rails db:setup` (o `bin/rails db:seed` si la base ya existe) crea estos usuarios para entrar al backend en `/session/new`:

| Rol | Email | Contraseña | Puede |
|---|---|---|---|
| Administrador | `admin@rubipticos.test` | `admin1234` | Todo el backend |
| Editor de puntajes | `editor@rubipticos.test` | `editor1234` | Solo editar puntos y multiplicadores |

Un usuario desactivado no puede iniciar sesión, y si ya estaba logueado pierde la sesión en el siguiente pedido.

Los admins gestionan los usuarios en **Usuarios** (`/admin/users`): alta, edición, cambio de rol, nueva contraseña (reemplaza al "olvidé mi contraseña") y desactivar/reactivar. Los usuarios no se borran. Nadie puede desactivarse ni quitarse el rol a sí mismo, y siempre tiene que quedar al menos un admin activo.

## Decisiones de diseño

- **Código en inglés, interfaz en español.** Los modelos, controladores y servicios usan nombres en inglés (`Cryptic`, `Player`, `Game`, `CrypticSynchronizer`), así Rails pluraliza sin configuración extra. Todo lo que ve el usuario está en español (`config.i18n.default_locale = :es`, con la gema `rails-i18n` para los mensajes de validación).
- **Hora de Argentina.** `config.time_zone = "America/Argentina/Buenos_Aires"`. Para fechas usamos `Date.current` y `Time.current`, nunca `Date.today`.
- **Bootstrap con cssbundling-rails.** El SCSS se compila con `sass` desde `node_modules`. El JS de Bootstrap se carga con importmap.
  - `postcss-cli` está fijado en la v11 y `chokidar` en la v4 (con `resolutions` en `package.json`), porque las versiones nuevas necesitan Node 22.12 o superior.
- **Autenticación con el generador de Rails 8** (`bin/rails g authentication`), sin Devise. Los usuarios del backend (`User`) tienen un rol (`admin` o `score_editor`) y pueden desactivarse. No hay recuperación de contraseña por email: la reinicia un admin.
  - **Todos los controladores piden login por defecto.** Las pantallas públicas (el juego, el ranking, etc.) tienen que declararlo explícitamente:
    ```ruby
    class GamesController < ApplicationController
      allow_unauthenticated_access
    end
    ```
  - Los controladores del backend van en el namespace `Admin` y heredan de `Admin::BaseController`, que usa el layout `admin`.
  - **Permisos por rol: por defecto, solo admins.** Todo controlador del backend rechaza al editor de puntajes, aunque escriba la URL a mano (lo redirige al panel con un aviso). Los pocos que el editor sí puede usar lo habilitan explícitamente:
    ```ruby
    class Admin::DifficultiesController < Admin::BaseController
      allow_score_editor                            # todo el controlador
      # allow_score_editor only: %i[ index update ] # o solo algunas acciones
    end
    ```
    Si se olvidan de esto, la pantalla queda solo para admins (el error "seguro"). Para ocultar links en las vistas: `Current.user.admin?`.
- **Configuración del juego en la base, no en el código.** Se edita desde el backend y la cargan los seeds:
  - `CrypticType`: los 13 tipos de la API (`key: "anagrama"`) con su nombre para mostrar y sus `points` (10 a 1000).
  - `Difficulty`: fácil, medio y avanzado (`key: "medio"`) con su `multiplier` (mayor que 0 y hasta 5) y su `reference_seconds` (60/180/300). El tiempo de referencia es fijo: no se puede cambiar.
  - `Setting.current`: una sola fila con la URL de la fuente de crípticos y el texto de bienvenida.
  - Los crípticos referencian su tipo y su dificultad por foreign key. Las partidas guardan sus puntos al resolverse, así que cambiar la configuración no recalcula las partidas anteriores.
- **Lógica de negocio en `app/services/`.** Puntaje, rachas y sincronización van en servicios, no en los controladores.
- **Tests con Minitest**, el framework que trae Rails.
- **Catálogo de crípticos**: se usa la API de la cátedra sin modificaciones (`https://ecorrons.github.io/cryptics-api/v1/cryptics.json`).
- **El modelo `Cryptic` verifica cada críptico por sí mismo.** Además de los obligatorios, la enumeración y que los fragmentos aparezcan en el enunciado, `WordplayValidator` (`app/validators/`) chequea el juego de palabras de los tipos que se pueden verificar sin un diccionario: oculta, anagrama, iniciales, finales y doble definición. En iniciales y finales se ignoran las palabras de unión (`y`, `e`, `o`, `u`, `ni`): «Colas de álbum, casa y amor» da MAR, no MAYR.
  - Las listas (`definitions`, `indicators`, `material`) son columnas JSON, y la base exige que sean listas (`json_type(...) = 'array'`).
  - Para comparar palabras está `TextNormalizer.letters` (`lib/`): sin tildes, mayúsculas, espacios ni signos, y la Ñ distinta de la N. Para la respuesta del jugador: `cryptic.correct_answer?(intento)`.
- **Sincronización con `CrypticSynchronizer`** (`app/services/`): `CrypticSynchronizer.call(user: Current.user)` devuelve un `Synchronization` con el resultado (`success`, `unchanged` o `failed`), los contadores y los rechazos con id y motivo (`sync.summary` lo resume en una línea).
  - HTTP con `Net::HTTP` (librería estándar), timeout de 10 s. Cualquier error de red, HTTP o JSON se registra como `failed` y no toca la base. La importación corre en una transacción.
  - Un catálogo vacío se trata como error: si no, desactivaría todos los crípticos.
  - Un críptico existente que llega inválido se rechaza y conserva su versión anterior.
  - **Desactivados**: la sincronización solo cambia `active` de los que ella misma desactivó (`deactivated_by_sync`). Si vuelven a la fuente, se reactivan. Los que desactivó un admin a mano siguen desactivados.
  - En los tests, WebMock simula las respuestas HTTP. Hay una copia de los dos catálogos de la cátedra en `test/fixtures/files/`.
  - **Pantalla de sincronización** (`/admin/synchronizations`, solo admins): botón «Sincronizar ahora», informe de cada sincronización e historial (las últimas 50).
    - El botón (`POST`) llama al servicio y redirige al informe. Muestra los 4 contadores, los rechazados con id y motivo, o el error si falló.
    - La sincronización corre dentro del pedido, así que puede tardar hasta 10 s. Mientras tanto, `data-turbo-submits-with` deshabilita el botón para que no se mande dos veces.
- **Los seeds sincronizan con el mismo servicio.** `db/seeds.rb` crea los usuarios, los tipos, las dificultades y la configuración, y después llama a `CrypticSynchronizer.call`, igual que el botón del backend. Así `db:setup` deja los 42 crípticos listos para jugar.
  - Son idempotentes: correrlos de nuevo no duplica nada, y la sincronización informa «Sin cambios».
  - Si no hay conexión, el `db:setup` no se corta: carga todo lo demás, registra la sincronización fallida y avisa que hay que reintentar con `bin/rails db:seed` o con «Sincronizar ahora».
  - **Datos de ejemplo para evaluar:** 6 jugadores con 27 partidas de los últimos 10 días.
    - Hay partidas resueltas, rendidas, una en curso y una sin empezar.
    - `Ana_Cripto` tiene una racha larga y `Troll99` está bloqueado, para probar que no sale en el ranking.
    - Los puntos los calcula `ScoreCalculator`.
    - Los «azares» usan `Random.new` con semilla fija, así que `db:setup` genera siempre los mismos datos.
- **Crípticos en el backend** (`/admin/cryptics`, solo admins): listado con filtros por dificultad, tipo, estado y origen, y detalle de cada críptico. No se crean ni se editan a mano: vienen de la fuente.
  - Los filtros viajan en la URL (`?status=inactive&difficulty_id=2`) y los aplica `Cryptic.filter_by`, que ignora los vacíos y los valores desconocidos.
  - Activar y desactivar es un recurso anidado, `resource :activation` (`POST` activa y `DELETE` desactiva), en vez de una acción `toggle`. `cryptic.activate!` y `cryptic.deactivate!` borran la marca `deactivated_by_sync`: desde ese momento es una decisión del admin.
  - **Estadísticas** con `CrypticStats.for(ids)`: una sola consulta agrupada (`GROUP BY cryptic_id`) para toda la tabla.
    - *Veces jugado* cuenta las partidas en las que apretaron Jugar, sin las `pending`.
    - *% resuelto* es resueltas sobre terminadas (las que están en curso no cuentan).
    - *Tiempo promedio* es solo el de las resueltas.
    - Sin datos se muestra «—», no 0.
- **Críptico del día** (`DailyCryptic`, extra para grupos de 4-5): el mismo para todos, elegido a partir de la fecha. Vale el doble.
  - Los candidatos son los crípticos activos con `daily_eligible` (columna en `cryptics`, `true` por defecto), ordenados por `source_id`. La posición del elegido es `SHA256("2026-12-02") % cantidad`: misma fecha → mismo críptico.
  - El de hoy se guarda en `daily_cryptics` (fecha única) la primera vez que se pide. Así no cambia en el medio del día aunque se sincronice el catálogo. Solo se vuelve a elegir si un admin lo desactiva.
  - En el juego:
    - En `/jugar`, el botón «Jugar el críptico del día» (`POST /partidas` con `daily`) crea la partida con `Game.assign_daily(player)`, que usa `DailyCryptic.today` en vez de elegir al azar. Si ya lo jugó, avisa.
    - `game.daily?` dice si la partida es del críptico del día: el día en que apretó Jugar, o hoy si todavía no empezó. Al resolverla, `Game#solve!` pasa `daily: daily?` al `ScoreCalculator` (× 2), y la partida lo muestra («Críptico del día (vale el doble)»).
    - `daily_share_text(game, url:)` y `whatsapp_share_url(text)` (`DailyCrypticHelper`) arman el texto para compartir por WhatsApp sin revelar la respuesta.
  - En el backend: el panel muestra el de hoy y los próximos 6 días. En el detalle de cada críptico, el admin puede permitirlo o sacarlo del críptico del día (`resource :daily_eligibility`).
- **Tabla de posiciones** (`Leaderboard`, `app/models/`): una sola consulta agrupada por jugador sobre sus partidas resueltas.
  - En cada pestaña aparece quien resolvió al menos un críptico ahí (y en la dificultad elegida). Los resueltos, el tiempo promedio y el % sin pistas son de esas mismas partidas. Los bloqueados no aparecen (`Player.unblocked`).
  - «Esta semana» cuenta lo resuelto desde el lunes a las 00:00, hora de Argentina.
  - «Mejores rachas» ordena por la racha activa (sigue viva si resolvió hoy o ayer) y, si empatan, por la mejor racha. La insignia muestra la mejor racha de cada jugador.
  - «% sin pistas» es el porcentaje de sus resueltos en los que no pidió ninguna pista.
- **Jugadores en el backend** (`/admin/players`, solo admins): listado por nombre con el puntaje total (todas sus partidas resueltas), la racha actual y la mejor racha.
  - **Bloquear** es un recurso anidado, `resource :block` (`POST` bloquea y `DELETE` desbloquea), como la activación de los crípticos. Un bloqueado no aparece en la tabla y su nombre se guarda en `blocked_names`: nadie puede volver a elegirlo (sin distinguir mayúsculas), aunque él se cambie el nombre. Sigue bloqueado hasta que el admin lo desbloquee; en el listado se ve el nombre que se le bloqueó. Desbloquear (para deshacer un error) libera ese nombre. Puede seguir jugando, porque el enunciado solo pide sacarlo de la tabla.
  - **Reiniciar la tabla** no borra partidas (el historial queda en la base): guarda el momento en `Setting#leaderboard_reset_at` y «Esta semana» e «Histórico» cuentan solo lo resuelto desde ahí. «Mejores rachas» no cambia: la racha es del jugador y también es el bonus de su puntaje.
    - Tampoco se reinician las rachas ni su factor en el puntaje: reiniciar la tabla reinicia la competencia, no los hábitos del jugador. El enunciado define una sola forma de perder la racha (pasar un día sin jugar), y la misma ventaja del que viene con racha ya existe cada lunes en «Esta semana».

## Guía de estilos

La app tiene un estilo "rubí": fondo pergamino claro, detalles en rojo rubí y esquinas cortadas en diagonal, como una gema tallada. Los estilos están en `app/assets/stylesheets/ruby/`:

| Archivo | Qué tiene |
|---|---|
| `_variables.scss` | Paleta, tipografías y variables de Bootstrap que pisamos. Se carga **antes** de Bootstrap. |
| `_components.scss` | Clases propias reutilizables. Se carga **después** de Bootstrap. |

### Paleta y tipografías

| Variable | Color | Uso |
|---|---|---|
| `$ruby-600` | `#C81E3D` | Color principal (`$primary`) |
| `$ruby-700` | `#9E122C` | Links, errores (`$danger`) |
| `$ruby-50` … `$ruby-200` | rosados claros | Fondos suaves y bordes |
| `$parchment-100` | `#FAFAF7` | Fondo de la página |
| `$ink` / `$ink-muted` / `$ink-faint` | grises cálidos | Texto principal, secundario y apagado |

- **Cinzel** (`.brand-title`): solo para la marca "RUBÍPTICOS".
- **Newsreader** (serif): títulos `h1`…`h6`, las pistas y los textos en itálica.
- **Plus Jakarta Sans**: texto general, formularios y botones.
- **JetBrains Mono** (`.font-monospace`, `.eyebrow`): números, contadores, temporizadores y etiquetas.

Las fuentes se cargan desde Google Fonts en `app/views/layouts/_fonts.html.erb`, que ya incluyen los layouts `application` y `admin`.

### Bootstrap ya viene "pintado"

Usen las clases de Bootstrap de siempre: `btn btn-primary`, `btn-outline-primary`, `form-control`, `alert alert-danger`, `badge`, `container`, `row`/`col`, etc. Ya salen con los colores y tipografías del estilo rubí. Las clases propias son solo para lo que Bootstrap no tiene.

### Clases propias

| Clase | Para qué |
|---|---|
| `card-gem-frame` + `card-gem` | Tarjeta blanca tallada con filetes rubí arriba y abajo (ej.: la pista del críptico). |
| `card-gem__corner card-gem__corner--tl` (`tr`, `bl`, `br`) | Rombitos en las esquinas de la tarjeta. |
| `btn-gem` | Botón rubí principal con brillo (la acción más importante de la pantalla). |
| `facet-chamfer-sm` / `facet-chamfer-lg` | Esquinas cortadas en diagonal (7px / 14px) en cualquier elemento: casilleros de letras, badges, etc. |
| `eyebrow` | Etiqueta chica en mayúsculas y monoespaciada ("ACERTIJO CRÍPTICO"). |
| `brand-title` / `brand-tagline` | La marca "RUBÍPTICOS" y la bajada en itálica. |
| `gem-rule` | Línea separadora fina rubí que se desvanece en los extremos. |
| `gem-diamond` | Rombito decorativo. |
| `gem-sheen` | Reflejo de luz sobre un elemento. |
| `badge-role` | Badge chico con borde rubí. |
| `bg-ruby-crystal` | Fondo pergamino con enrejado (ya lo tiene el `<body>` de los layouts). |

Logo del rubí: `<%= render "shared/gem_logo" %>` (o `size: :lg` para el grande).

### Ejemplo

```erb
<div class="card-gem-frame">
  <section class="card-gem p-4 text-center">
    <span class="card-gem__corner card-gem__corner--tl"></span>
    <span class="card-gem__corner card-gem__corner--tr"></span>
    <span class="card-gem__corner card-gem__corner--bl"></span>
    <span class="card-gem__corner card-gem__corner--br"></span>

    <div class="eyebrow mb-2">Acertijo críptico</div>
    <h1 class="h2">«Mi metido en el hogar da una prenda» <span class="font-monospace text-primary">(6)</span></h1>

    <button class="btn btn-gem px-4 py-2 mt-3">Comprobar palabra</button>
  </section>
</div>
```

> `card-gem` usa `clip-path` para cortar las esquinas, y eso recorta la sombra. Por eso la sombra y el borde van en el `card-gem-frame` de afuera: no se olviden del envoltorio.

### Reglas para no pisarnos

- **No modifiquen `_variables.scss` ni `_components.scss` sin avisar**: los usa todo el equipo. Si falta algo general, propónganlo en el PR.
- **Estilos propios de una pantalla van en su propio archivo**, por ejemplo `ruby/_game.scss` o `ruby/_ranking.scss`, importado al final de `app/assets/stylesheets/application.bootstrap.scss`.
- **Usen las variables, no colores sueltos**: `$ruby-600` en vez de `#C81E3D`.
- **No usen `style="..."` salvo para un ajuste puntual** (un ancho máximo, por ejemplo).
- Los avisos `Deprecation Warning` al compilar el CSS son normales: vienen de que Bootstrap 5 todavía usa `@import`. Mientras termine con `clean exit`, compiló bien.

## Cómo trabajamos

- Una rama por issue, con el número adelante: `git checkout -b 12-flujo-partida`.
- Nadie commitea directo a `main`. Cada cambio entra por un pull request con `Closes #N`, revisado por otrx integrante.
- Antes de abrir el PR: `git pull origin main` en tu rama y verificar que la app levanta.
- Si hay conflicto en `db/schema.rb`: quedarse con la versión de `main` y correr `bin/rails db:migrate`.

## Integrantes

Tomi · Valen · Mati · Fran
