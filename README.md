# Rubípticos

Trabajo Final Integrador de TTPS opción Ruby (cursada 2026): un sitio para jugar a crípticos en español, hecho con Ruby on Rails.

- **Sitio público**: elegir un nombre, jugar crípticos por dificultad (o el críptico del día), pedir pistas, sumar puntos y rachas, y competir en la tabla de posiciones.
- **Backend** (`/admin`): puntajes, configuración, catálogo de crípticos, sincronización, jugadores y usuarios.
- **Integración**: el catálogo se sincroniza desde la [API de la cátedra](https://github.com/ecorrons/cryptics-api).

## Requisitos técnicos

| Herramienta | Versión |
|---|---|
| Ruby | 3.4.13 o superior (en Windows: [RubyInstaller](https://rubyinstaller.org/) **con DevKit**) |
| Rails | 8.1 (lo instala `bundle install`) |
| Node.js | 22 (ver `.node-version`) |
| Yarn | 1.x (`npm install -g yarn`) |
| Base de datos | SQLite (no hay que instalar nada) |

`db:setup` necesita **conexión a internet**, porque los seeds sincronizan el catálogo desde la API de la cátedra. Si falla, se reintenta con `bin/rails db:seed`.

## Cómo levantar el proyecto

### Linux / macOS

```bash
git clone https://github.com/FerrerThomas/ruby-cryptic.git
cd ruby-cryptic
bundle install
yarn install
bin/rails db:setup
bin/dev
```

### Windows (PowerShell)

```powershell
git clone https://github.com/FerrerThomas/ruby-cryptic.git
cd ruby-cryptic
bundle install
yarn install
ruby bin/rails db:setup
```

`bin/dev` no funciona en PowerShell, así que se usan dos terminales:

```powershell
yarn watch:css           # terminal 1: compila el CSS
ruby bin/rails server    # terminal 2: el servidor
```

En los dos casos la app queda en http://localhost:3000. Los tests se corren con `bin/rails test`.

## Credenciales de prueba

Las crea `db:setup`. Se entra al backend en `/session/new`:

| Rol | Email | Contraseña | Puede |
|---|---|---|---|
| Administrador | `admin@rubipticos.test` | `admin1234` | Todo el backend |
| Editor de puntajes | `editor@rubipticos.test` | `editor1234` | Solo editar puntos y multiplicadores |

Los jugadores no tienen contraseña: eligen un nombre en el sitio. Los seeds también crean 6 jugadores de ejemplo con partidas de los últimos días, para que la tabla y las rachas tengan datos.

**Para recorrer:** `/` (inicio), `/jugar`, `/racha`, `/tabla`, `/como-se-juega` y `/admin`. Para ver el informe de errores de la sincronización, en *Configuración* cambiar la fuente a `https://ecorrons.github.io/cryptics-api/v1/cryptics_with_errors.json` y apretar *Sincronizar ahora*.

## Decisiones de diseño

- **Código en inglés, interfaz en español.** Los modelos y controladores van en inglés (`Cryptic`, `Game`) y lo que ve el usuario, en español (`rails-i18n`, URLs como `/racha` o `/tabla`). Todo funciona en hora de Argentina.
- **Validaciones en el modelo y en la base.** Cada regla está en el modelo y también en la base (`null: false`, índices únicos, foreign keys y `CHECK`).
- **Lógica fuera de los controladores.** El puntaje, las rachas y la sincronización son servicios en `app/services/` (`ScoreCalculator`, `StreakTracker`, `CrypticSynchronizer`). La partida, la tabla y el críptico del día son modelos.
- **Hotwire y Bootstrap**, sin framework de frontend. Stimulus solo para detalles (cronómetro, tema oscuro, contadores). El estilo propio está en la [guía de estilos](Docs/guia-de-estilos.md).
- **Autenticación con el generador de Rails 8**, sin Devise. Los usuarios del backend tienen rol `admin` o `score_editor`. El permiso se controla en el servidor: por defecto, cada pantalla del backend es solo para admins, y las que puede usar el editor lo declaran con `allow_score_editor`. Los usuarios no se borran, se desactivan, y siempre queda al menos un admin activo. No hay recuperación de contraseña por email: la cambia un admin.
- **Configuración en la base.** Los puntos de cada tipo, el multiplicador de cada dificultad, la URL de la fuente y el texto de bienvenida se editan desde el backend. El tiempo de referencia de cada dificultad es fijo (60, 180 y 300 s).
- **Jugador sin cuenta.** Se identifica con un token en una cookie firmada: si alguien la edita, Rails la descarta. Los puntos y la racha son del jugador, no del nombre, así que cambiarse el nombre no pierde nada.
- **El servidor decide la partida.** Valida la respuesta (sin tildes, mayúsculas ni espacios, con la Ñ distinta de la N), cuenta los intentos (máximo 5) y mide el tiempo desde que se aprieta *Jugar*. La respuesta no llega al navegador hasta que termina la partida, y el cronómetro de la pantalla es solo visual. Cada críptico se juega una sola vez por jugador.
- **Puntaje:** `base × tiempo × pistas × racha`, × 2 si es el críptico del día, con un mínimo de 10. Usa `Rational` para que el ejemplo del enunciado dé exactamente 144. Los puntos se guardan al resolver, así que cambiar la configuración no recalcula partidas viejas.
- **Racha:** días seguidos con al menos un críptico resuelto. Rendirse no cuenta.
- **Sincronización:** si la fuente falla (red, HTTP o JSON), se registra el error y no se toca la base. Los crípticos inválidos se rechazan con su motivo. Los que desaparecen de la fuente se desactivan, no se borran, y vuelven si reaparecen. Los que desactivó un admin a mano siguen desactivados.
- **Críptico del día** (extra): el mismo para todos, elegido a partir de la fecha y guardado en la base, así no cambia durante el día. Vale el doble y se puede compartir por WhatsApp sin revelar la respuesta.
- **Tabla de posiciones:** semanal (desde el lunes), histórica y por rachas, con filtro por dificultad. Bloquear a un jugador lo saca de la tabla y reserva su nombre. Reiniciar la tabla no borra partidas: guarda la fecha y desde ahí cuenta de nuevo.
- **Tests con Minitest**, sin paralelizar porque SQLite se bloquea con hilos. El CI corre los tests, RuboCop, Brakeman y bundler-audit.

## Integrantes

Tomi ([@FerrerThomas](https://github.com/FerrerThomas)), Valen ([@Valen-Senessi](https://github.com/Valen-Senessi)), Mati ([@MatiasFischer](https://github.com/MatiasFischer)) y Fran ([@franciscoacosta31](https://github.com/franciscoacosta31)).
