Rails.application.routes.draw do
  # Sitio público: sin login, el jugador se identifica con una cookie firmada.
  # Las URLs que ve el jugador van en español (path:); los controladores y los
  # helpers siguen en inglés como el resto del código (streak_path → /racha).
  root "home#show"
  resource :streak, only: :show, path: "racha"                 # Mi racha
  resource :leaderboard, only: :show, path: "tabla"            # Tabla de posiciones
  resource :instructions, only: :show, path: "como-se-juega"   # Cómo se juega

  # El jugador: elegir nombre (/jugador/nuevo) y cambiarlo (/jugador/editar).
  resource :player, only: %i[ new create edit update ], path: "jugador",
                    path_names: { new: "nuevo", edit: "editar" }
  # «Empezar como otro jugador»: borra la cookie, no al jugador (ver PlayerSessionsController).
  resource :player_session, only: :destroy, path: "jugador/sesion"

  resource :session

  # Backend de administración (requiere login)
  namespace :admin do
    root "dashboard#index"

    # Puntos por tipo y multiplicadores (admin y editor de puntajes)
    resource :scores, only: %i[ edit update ]

    # URL de la fuente de crípticos y texto de bienvenida (solo admin)
    resource :settings, only: %i[ edit update ]

    # Usuarios del backend (solo admin). No se borran: se desactivan.
    resources :users, only: %i[ index new create edit update ] do
      member do
        patch :deactivate
        patch :activate
      end
    end

    # Sincronización del catálogo (solo admin):
    #   GET  /admin/synchronizations      historial + botón «Sincronizar ahora»
    #   POST /admin/synchronizations      sincroniza (llama a CrypticSynchronizer)
    #   GET  /admin/synchronizations/:id  informe de una sincronización
    resources :synchronizations, only: %i[ index show create ]

    # Listado y detalle de crípticos (solo admin). Activar = POST, desactivar = DELETE:
    #   POST   /admin/cryptics/:cryptic_id/activation
    #   DELETE /admin/cryptics/:cryptic_id/activation
    resources :cryptics, only: %i[ index show ] do
      resource :activation, only: %i[ create destroy ], module: :cryptics
      # Puede salir como críptico del día (#28): POST = sí, DELETE = no.
      resource :daily_eligibility, only: %i[ create destroy ], module: :cryptics
    end

    # Jugadores (solo admin, #24): listado con puntaje y racha. Bloquear = POST,
    # desbloquear = DELETE, igual que la activación de los crípticos:
    #   POST   /admin/players/:player_id/block
    #   DELETE /admin/players/:player_id/block
    resources :players, only: :index do
      resource :block, only: %i[ create destroy ], module: :players
    end
    # Reiniciar la tabla de posiciones: POST /admin/leaderboard_reset
    resource :leaderboard_reset, only: :create
  end

  # --- Sitio público: partida (#12) ---
  # /jugar: elegir dificultad, o retomar la partida que quedó sin terminar.
  get "jugar", to: "games#new", as: :play
  # /partidas/:id: la partida. PATCH /partidas/:id/empezar: botón Jugar (arranca el reloj).
  # POST /partidas/:id/responder: un intento de respuesta (#13).
  # PATCH /partidas/:id/rendirse: botón Rendirse (#15).
  # POST /partidas/:id/pista: la siguiente pista (#14).
  resources :games, path: "partidas", only: %i[ create show ] do
    patch :start, on: :member, path: "empezar"
    post :answer, on: :member, path: "responder"
    patch :surrender, on: :member, path: "rendirse"
    post :hint, on: :member, path: "pista"
  end

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker
end
