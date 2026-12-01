# Portada del sitio público: el texto de bienvenida que edita el admin.
class HomeController < ApplicationController
  allow_unauthenticated_access

  def show
    @welcome_text = Setting.current.welcome_text
  end
end
