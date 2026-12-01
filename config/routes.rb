Rails.application.routes.draw do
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
  end

  # --- Sitio público: partida (#12) ---
  # /jugar: elegir dificultad, o retomar la partida que quedó sin terminar.
  get "jugar", to: "games#new", as: :play
  # /partidas/:id: la partida. PATCH /partidas/:id/empezar: botón Jugar (arranca el reloj).
  resources :games, path: "partidas", only: %i[ create show ] do
    patch :start, on: :member, path: "empezar"
  end

  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
