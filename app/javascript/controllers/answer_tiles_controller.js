import { Controller } from "@hotwired/stimulus"

// La respuesta se escribe en las casillas, como en un crucigrama.
//
// El que recibe el teclado sigue siendo un <input> de verdad (name="answer"): queda
// encima de las casillas, invisible (ver .game-answer.is-typing en _game.scss). Así
// anda el teclado del celular, pegar, el autocompletado apagado y el lector de pantalla,
// y el formulario se manda igual que antes. Este controlador solo dibuja cada letra en
// su casilla y marca dónde va la próxima.
//
// Solo letras (con tildes y Ñ): los espacios y signos no ocupan casilla, y el servidor
// igual compara normalizado (TextNormalizer). No se escribe más de lo que entra.
// Sin JavaScript no pasa nada de esto: las casillas quedan vacías y el input se ve.
export default class extends Controller {
  static targets = ["input", "tile", "hint"]

  connect() {
    if (!this.hasTileTarget) return

    this.element.classList.add("is-typing")
    if (this.hasHintTarget) this.hintTarget.hidden = false
    this.inputTarget.maxLength = this.tileTargets.length
    this.update()
  }

  update(event) {
    const letters = this.letters(this.inputTarget.value)
    // Mientras el teclado del celular «compone» una palabra (Android), reescribir el
    // input duplica letras: ahí solo se dibuja, y se limpia cuando termina.
    if (!event?.isComposing && letters.join("") !== this.inputTarget.value) {
      this.inputTarget.value = letters.join("")
    }

    const focused = document.activeElement === this.inputTarget
    this.tileTargets.forEach((tile, index) => {
      tile.textContent = letters[index] ? letters[index].toLocaleUpperCase("es") : ""
      tile.classList.toggle("is-typed", Boolean(letters[index]))
      // La casilla donde va la próxima letra (o la última, si ya están todas).
      const current = Math.min(letters.length, this.tileTargets.length - 1)
      tile.classList.toggle("is-current", focused && index === current)
    })
    if (focused) this.keepCaretAtEnd()
  }

  // Se escribe y se borra siempre desde el final: las flechas no mueven el cursor a
  // otra casilla (sería confuso, porque el cursor real no se ve).
  keepCaretAtEnd() {
    const end = this.inputTarget.value.length
    if (this.inputTarget.selectionStart !== end || this.inputTarget.selectionEnd !== end) {
      this.inputTarget.setSelectionRange(end, end)
    }
  }

  letters(value) {
    return Array.from(value.replace(/[^\p{L}]/gu, "")).slice(0, this.tileTargets.length)
  }
}
