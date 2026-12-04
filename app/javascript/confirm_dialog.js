// Diálogo de confirmación del sitio, en lugar del confirm() del navegador.
// Lo usa Turbo para todos los data-turbo-confirm (rendirse, empezar como otro jugador,
// bloquear o desactivar en el backend): las vistas no cambian.
//
// Opcional, en el mismo <form> que tiene data-turbo-confirm:
//   data-confirm-title="¿Te rendís?"   título grande arriba del mensaje
//   data-confirm-button="Rendirme"     texto del botón que confirma (si no, «Confirmar»)
//
// Es un <dialog> nativo: Esc cancela, el foco queda adentro y vuelve al botón al cerrar.
import "@hotwired/turbo-rails" // deja Turbo en window.Turbo

function buildDialog() {
  const dialog = document.createElement("dialog")
  dialog.className = "confirm-dialog"
  dialog.setAttribute("aria-labelledby", "confirm-dialog-title")
  dialog.setAttribute("aria-describedby", "confirm-dialog-message")
  dialog.innerHTML = `
    <form method="dialog" class="confirm-dialog__body">
      <span class="confirm-dialog__mark" aria-hidden="true"></span>
      <h2 id="confirm-dialog-title" class="confirm-dialog__title"></h2>
      <p id="confirm-dialog-message" class="confirm-dialog__message"></p>
      <div class="confirm-dialog__actions">
        <button value="cancel" class="confirm-dialog__cancel">Cancelar</button>
        <button value="confirm" class="btn btn-gem px-4 confirm-dialog__confirm"></button>
      </div>
    </form>`
  // Clic afuera de la tarjeta (en el fondo oscuro) = cancelar.
  dialog.addEventListener("click", (event) => {
    if (event.target === dialog) dialog.close("cancel")
  })
  document.body.append(dialog)
  return dialog
}

function confirmWithDialog(message, element) {
  // Turbo reemplaza el <body> al navegar: si el diálogo ya no está, se arma de nuevo.
  const dialog = document.querySelector("dialog.confirm-dialog") || buildDialog()
  const title = element?.dataset?.confirmTitle

  dialog.querySelector(".confirm-dialog__title").textContent = title || message
  const text = dialog.querySelector(".confirm-dialog__message")
  text.textContent = title ? message : ""
  text.hidden = !title
  dialog.querySelector(".confirm-dialog__confirm").textContent = element?.dataset?.confirmButton || "Confirmar"

  dialog.returnValue = ""
  dialog.showModal()
  dialog.querySelector(".confirm-dialog__cancel").focus() // lo seguro primero

  return new Promise((resolve) => {
    dialog.addEventListener("close", () => resolve(dialog.returnValue === "confirm"), { once: true })
  })
}

// Turbo 8 nuevo usa Turbo.config.forms.confirm; los anteriores, setConfirmMethod.
const { Turbo } = window
if (Turbo?.config?.forms) {
  Turbo.config.forms.confirm = confirmWithDialog
} else {
  Turbo?.setConfirmMethod(confirmWithDialog)
}
