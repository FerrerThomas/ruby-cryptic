import { Controller } from "@hotwired/stimulus"

// Casillas del nombre (players/_form): mientras el jugador escribe, cada letra
// ocupa una casilla tallada y al lado se ve la enumeración, como la respuesta de
// un críptico: "Ñandú Veloz" → (5, 5). El servidor ya las dibuja con el nombre
// actual, así que sin JavaScript se ve igual (solo que no sigue lo que se escribe).
//
// Con JavaScript, además, el nombre se escribe directo en las casillas: el <input>
// queda encima, invisible pero con el teclado (.player-form.is-typing en _site.scss),
// y la casilla donde va la próxima letra se marca con un cursor que titila. Se escribe
// y se borra desde el final, porque el cursor real no se ve.
//
//   <form data-controller="player-name">
//     <div data-player-name-target="tiles"></div>
//     <span data-player-name-target="enumeration"></span>
//     <input minlength="3" data-player-name-target="input" data-action="player-name#render">
export default class extends Controller {
  static targets = ["input", "tiles", "enumeration"]

  connect() {
    this.element.classList.add("is-typing")
    this.render()
  }

  render() {
    // NFC: que "ú" sea una sola letra aunque el teclado la mande como u + tilde.
    const value = this.inputTarget.value.normalize("NFC")
    const words = value.trim().split(/\s+/).filter(Boolean).map((word) => [...word])
    const letters = words.reduce((sum, word) => sum + word.length, 0)
    const min = this.inputTarget.minLength > 0 ? this.inputTarget.minLength : 0

    // Lo que tiene que haber, en orden: casillas con letra, un hueco entre palabras
    // y casillas vacías hasta llegar al mínimo.
    const items = []
    words.forEach((word, index) => {
      if (index > 0) items.push(null)
      word.forEach((char) => items.push(char.toLocaleUpperCase("es")))
    })
    // Si acaba de escribir un espacio, el hueco aparece ya (si no, no vería que lo puso).
    if (words.length && /\s$/.test(value)) items.push(null)
    for (let i = letters; i < min; i++) items.push("")

    // Mientras escribe, la casilla de la próxima letra: la primera vacía o, pasado el
    // mínimo, una más al final (mientras no llegue al máximo).
    let current = -1
    if (document.activeElement === this.inputTarget) {
      current = items.indexOf("")
      const max = this.inputTarget.maxLength > 0 ? this.inputTarget.maxLength : Infinity
      if (current === -1 && value.length < max) current = items.push("") - 1
    }

    this.sync(items, current)
    if (current !== -1) this.keepCaretAtEnd()
    this.tilesTarget.style.setProperty("--tiles", Math.max(letters, min) + Math.max(words.length - 1, 0) * 0.5)
    this.enumerationTarget.textContent = words.length ? `(${words.map((word) => word.length).join(", ")})` : ""
  }

  // Cambia solo las casillas que cambiaron: así la animación de "casilla nueva"
  // (en el CSS) le toca únicamente a la letra que se acaba de escribir.
  sync(items, current = -1) {
    const children = this.tilesTarget.children

    items.forEach((item, index) => {
      const className = item === null ? "player-tiles__gap" :
        `player-tiles__tile${item ? " is-filled" : ""}${index === current ? " is-current" : ""}`
      let node = children[index]

      if (!node) {
        node = document.createElement("span")
        this.tilesTarget.append(node)
      }
      if (node.className !== className) node.className = className
      if (node.textContent !== (item || "")) node.textContent = item || ""
    })

    while (children.length > items.length) children[children.length - 1].remove()
  }

  keepCaretAtEnd() {
    const end = this.inputTarget.value.length
    if (this.inputTarget.selectionStart !== end || this.inputTarget.selectionEnd !== end) {
      this.inputTarget.setSelectionRange(end, end)
    }
  }
}
