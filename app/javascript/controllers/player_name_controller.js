import { Controller } from "@hotwired/stimulus"

// Casillas del nombre (players/_form): mientras el jugador escribe, cada letra
// ocupa una casilla tallada y al lado se ve la enumeración, como la respuesta de
// un críptico: "Ñandú Veloz" → (5, 5). El servidor ya las dibuja con el nombre
// actual, así que sin JavaScript se ve igual (solo que no sigue lo que se escribe).
//
//   <form data-controller="player-name">
//     <div data-player-name-target="tiles"></div>
//     <span data-player-name-target="enumeration"></span>
//     <input minlength="3" data-player-name-target="input" data-action="player-name#render">
export default class extends Controller {
  static targets = ["input", "tiles", "enumeration"]

  connect() {
    this.render()
  }

  render() {
    // NFC: que "ú" sea una sola letra aunque el teclado la mande como u + tilde.
    const words = this.inputTarget.value.normalize("NFC").trim().split(/\s+/).filter(Boolean).map((word) => [...word])
    const letters = words.reduce((sum, word) => sum + word.length, 0)
    const min = this.inputTarget.minLength > 0 ? this.inputTarget.minLength : 0

    // Lo que tiene que haber, en orden: casillas con letra, un hueco entre palabras
    // y casillas vacías hasta llegar al mínimo.
    const items = []
    words.forEach((word, index) => {
      if (index > 0) items.push(null)
      word.forEach((char) => items.push(char.toLocaleUpperCase("es")))
    })
    for (let i = letters; i < min; i++) items.push("")

    this.sync(items)
    this.tilesTarget.style.setProperty("--tiles", Math.max(letters, min) + Math.max(words.length - 1, 0) * 0.5)
    this.enumerationTarget.textContent = words.length ? `(${words.map((word) => word.length).join(", ")})` : ""
  }

  // Cambia solo las casillas que cambiaron: así la animación de "casilla nueva"
  // (en el CSS) le toca únicamente a la letra que se acaba de escribir.
  sync(items) {
    const children = this.tilesTarget.children

    items.forEach((item, index) => {
      const className = item === null ? "player-tiles__gap" : `player-tiles__tile${item ? " is-filled" : ""}`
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
}
