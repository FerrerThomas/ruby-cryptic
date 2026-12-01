module SiteNavigationHelper
  # Link del menú del sitio público. Queda resaltado cuando es la página actual.
  #
  #   <%= site_nav_link "Mi racha", streak_path, icon: "fire" %>
  #
  # Con `controller:` queda resaltado en cualquier página de ese controlador, no solo
  # en `path` (por ejemplo "Jugar" en /jugar y también en /partidas/:id):
  #
  #   <%= site_nav_link "Jugar", play_path, icon: "puzzle", controller: "games" %>
  #
  # `icon` es un nombre de Bootstrap Icons (https://icons.getbootstrap.com) sin el prefijo "bi-".
  def site_nav_link(label, path, icon:, controller: nil)
    active = controller ? controller_path == controller : current_page?(path)

    link_to path, class: class_names("site-nav__link", "is-active": active), aria: { current: (active ? "page" : nil) } do
      safe_join([ tag.i(class: "bi bi-#{icon}", aria: { hidden: true }), tag.span(label) ])
    end
  end
end
