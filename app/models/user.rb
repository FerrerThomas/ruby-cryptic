class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  # Si se borrara el usuario, el historial de sincronizaciones queda (sin admin).
  has_many :synchronizations, dependent: :nullify

  # admin: hace todo en el backend. score_editor: solo edita puntos y multiplicadores.
  enum :role, { admin: "admin", score_editor: "score_editor" }, validate: true

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :email_address, presence: true, uniqueness: true,
                            format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :active, inclusion: { in: [ true, false ] }
  # allow_nil: al editar sin escribir contraseña, no se valida (queda la que estaba).
  validates :password, length: { minimum: 8 }, allow_nil: true
  validate :keeps_an_active_admin, on: :update

  # Al desactivar a alguien se le cierran las sesiones abiertas.
  after_update_commit :end_sessions, if: -> { saved_change_to_active?(to: false) }

  scope :active, -> { where(active: true) }
  scope :inactive, -> { where(active: false) }
  # Activos primero, después por email.
  scope :for_listing, -> { order(active: :desc, email_address: :asc) }

  def active_admin?
    admin? && active?
  end

  private
    # Nadie puede dejar al backend sin administradores: no se puede desactivar
    # ni pasar a editor de puntajes al último admin activo.
    def keeps_an_active_admin
      was_active_admin = attribute_in_database(:role) == "admin" && attribute_in_database(:active)
      return unless was_active_admin && !active_admin?
      return if User.active.admin.where.not(id: id).exists?

      errors.add(:base, "Tiene que quedar al menos un administrador activo.")
    end

    def end_sessions
      sessions.destroy_all
    end
end
