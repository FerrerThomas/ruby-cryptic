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
