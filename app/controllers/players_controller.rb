# Pantallas del jugador: elegir nombre en la primera visita y cambiarlo después.
# «Empezar como otro jugador» está en PlayerSessionsController.
class PlayersController < ApplicationController
  allow_unauthenticated_access
  # Que un script no pueda crear jugadores sin parar y ocupar nombres (igual que el login del admin).
  rate_limit to: 10, within: 3.minutes, only: :create,
             with: -> { redirect_to new_player_path, alert: "Demasiados intentos. Probá de nuevo en unos minutos." }
  before_action :require_player, only: %i[ edit update ]
  before_action :redirect_if_already_playing, only: %i[ new create ]
  before_action :set_player, only: %i[ edit update ]

  def new
    @player = Player.new
  end

  def create
    @player = Player.new(player_params)

    if @player.save_with_unique_name
      remember_player(@player)
      redirect_to after_choosing_name_url, notice: "¡Hola, #{@player.name}! Ya podés jugar."
    else
      flash.now[:alert] = "No pudimos guardar ese nombre: revisá el campo marcado en rojo."
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  # Cambia solo el nombre: las partidas, los puntos y la racha son del jugador
  # (mismo id y mismo token), así que se conservan.
  def update
    @player.assign_attributes(player_params)

    if @player.save_with_unique_name
      redirect_to edit_player_path, notice: "Listo, ahora te llamás #{@player.name}."
    else
      flash.now[:alert] = "No se cambió el nombre: revisá el campo marcado en rojo."
      render :edit, status: :unprocessable_content
    end
  end

  private
    # Un objeto aparte del current_player: si el nombre nuevo es inválido, el
    # encabezado tiene que seguir mostrando el nombre que está guardado.
    def set_player
      @player = Player.find(current_player.id)
    end

    # Quien ya tiene jugador no crea otro desde acá: para eso está «Empezar como
    # otro jugador», que avisa antes que el actual no se puede recuperar.
    def redirect_if_already_playing
      redirect_to edit_player_path if current_player
    end

    def player_params
      params.expect(player: [ :name ])
    end
end
