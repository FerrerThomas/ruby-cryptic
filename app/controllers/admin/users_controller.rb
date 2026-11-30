# ABM de los usuarios del backend. Solo para admins (no tiene allow_score_editor).
# Los usuarios no se borran: se desactivan, así no se pierde su historial.
class Admin::UsersController < Admin::BaseController
  def index
    @users = User.for_listing
  end
end
