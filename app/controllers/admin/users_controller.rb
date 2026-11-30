# ABM de los usuarios del backend. Solo para admins (no tiene allow_score_editor).
# Los usuarios no se borran: se desactivan, así no se pierde su historial.
class Admin::UsersController < Admin::BaseController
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

  private
    def user_params
      params.expect(user: %i[ email_address role password password_confirmation ])
    end
end
