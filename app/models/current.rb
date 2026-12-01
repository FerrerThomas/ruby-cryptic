# Datos del request actual. Rails los reinicia solos al terminar cada request.
class Current < ActiveSupport::CurrentAttributes
  attribute :session # sesión del usuario del backend
  attribute :player  # jugador del sitio público
  delegate :user, to: :session, allow_nil: true
end
