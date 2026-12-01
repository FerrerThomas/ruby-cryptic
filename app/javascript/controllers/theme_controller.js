import { Controller } from "@hotwired/stimulus"

// Botón que alterna el tema claro / oscuro del sitio público y lo recuerda en
// localStorage. Es solo una preferencia visual (el enunciado lo permite); los
// puntos y todo lo importante están en la base.
//
// El tema guardado se aplica antes de pintar con layouts/_theme_script; este
// controlador solo lo cambia cuando el jugador aprieta el botón. El ícono lo
// elige el CSS según data-bs-theme, así que acá no hace falta tocarlo.
//
//   <button data-controller="theme" data-action="theme#toggle" aria-pressed="false">
export default class extends Controller {
  connect() {
    this.render()
  }

  toggle() {
    const theme = this.dark ? "light" : "dark"
    document.documentElement.setAttribute("data-bs-theme", theme)
    try { localStorage.setItem("theme", theme) } catch (error) {} // modo privado sin localStorage
    this.render()
  }

  get dark() {
    return document.documentElement.getAttribute("data-bs-theme") === "dark"
  }

  // aria-pressed le dice al lector de pantalla si el tema oscuro está activo.
  render() {
    this.element.setAttribute("aria-pressed", this.dark)
  }
}
