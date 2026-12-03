import { Controller } from "@hotwired/stimulus"

// Cronómetro de la partida en curso (#18). Es solo visual: el tiempo oficial lo
// calcula el servidor con started_at y la hora en que acierta (Game#solve!).
//
// El servidor manda cuántos segundos llevaba al dibujar la página y el cronómetro
// sigue desde ahí con el reloj monotónico del navegador (performance.now), así que
// no depende de la hora de la compu del jugador ni se atrasa si la pestaña estuvo
// en segundo plano. Sin JavaScript queda el tiempo que dibujó el servidor.
//
//   <dd data-controller="cronometro"
//       data-cronometro-elapsed-value="42"      segundos desde que apretó Jugar
//       data-cronometro-reference-value="60">   referencia de la dificultad
//     <time data-cronometro-target="display">0:42</time>
//   </dd>
export default class extends Controller {
  static targets = ["display"]
  static values = { elapsed: Number, reference: Number }

  connect() {
    this.startedAt = performance.now() - this.elapsedValue * 1000
    this.tick()
    this.timer = setInterval(() => this.tick(), 1000)
    // Al volver a la pestaña, actualizar en el momento (no esperar al próximo segundo).
    this.onVisible = () => { if (!document.hidden) this.tick() }
    document.addEventListener("visibilitychange", this.onVisible)
  }

  disconnect() {
    clearInterval(this.timer)
    document.removeEventListener("visibilitychange", this.onVisible)
  }

  tick() {
    const seconds = Math.max(0, Math.floor((performance.now() - this.startedAt) / 1000))
    this.displayTarget.textContent = this.format(seconds)
    this.displayTarget.setAttribute("datetime", `PT${seconds}S`)
    // Pasada la referencia, el tiempo empieza a restar puntos: se marca (ver _game.scss).
    this.element.classList.toggle("is-over", this.hasReferenceValue && seconds > this.referenceValue)
  }

  // 42 → "0:42", 125 → "2:05", 3725 → "1:02:05" (igual que GamesHelper#clock_time).
  format(seconds) {
    const hours = Math.floor(seconds / 3600)
    const minutes = Math.floor((seconds % 3600) / 60)
    const rest = String(seconds % 60).padStart(2, "0")
    return hours > 0 ? `${hours}:${String(minutes).padStart(2, "0")}:${rest}` : `${minutes}:${rest}`
  }
}
