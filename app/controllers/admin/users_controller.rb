# ABM de los usuarios del backend. Solo para admins (no tiene allow_score_editor).
#
# - Los usuarios no se borran: se desactivan, así no se pierde su historial.
# - Al editar, la contraseña en blanco no se cambia.
# - Nadie puede quitarse el rol ni desactivarse a sí mismo, y siempre tiene que
#   quedar al menos un admin activo (esto último lo valida el modelo User).
class Admin::UsersController < Admin::BaseController
  before_action :set_user, only: %i[ edit update deactivate activate ]

  def index
    @users = User.for_listing
  end

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)

    if @user.save
      redirect_to admin_users_path, notice: "Se creó el usuario #{@user.email_address}."
    else
      flash.now[:alert] = "No se creó el usuario: revisá los campos marcados en rojo."
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    attributes = user_params
    attributes = attributes.except(:password, :password_confirmation) if attributes[:password].blank?

    if own_user? && attributes.key?(:role) && attributes[:role] != @user.role
      @user.assign_attributes(attributes.except(:role))
      @user.errors.add(:role, "no lo podés cambiar en tu propio usuario")
      return render_edit_with_errors
    end

    if @user.update(attributes)
      redirect_to admin_users_path, notice: "Se guardaron los cambios de #{@user.email_address}."
    else
      render_edit_with_errors
    end
  end

  def deactivate
    if own_user?
      redirect_to admin_users_path, alert: "No podés desactivar tu propio usuario."
    elsif @user.update(active: false)
      redirect_to admin_users_path, notice: "Se desactivó a #{@user.email_address}: ya no puede entrar al backend."
    else
      redirect_to admin_users_path, alert: "No se desactivó a #{@user.email_address}. #{@user.errors.full_messages.to_sentence}"
    end
  end

  def activate
    @user.update!(active: true)
    redirect_to admin_users_path, notice: "Se reactivó a #{@user.email_address}."
  end

  private
    def set_user
      @user = User.find(params.expect(:id))
    end

    def own_user?
      @user == Current.user
    end

    def user_params
      params.expect(user: %i[ email_address role password password_confirmation ])
    end

    def render_edit_with_errors
      flash.now[:alert] = "No se guardaron los cambios: revisá los campos marcados en rojo."
      render :edit, status: :unprocessable_content
    end
end
