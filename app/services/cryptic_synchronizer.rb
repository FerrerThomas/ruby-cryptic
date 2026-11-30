require "net/http"

# Trae el catálogo de crípticos de la API (por HTTP) y lo guarda en la base.
# Devuelve el Synchronization que registra cómo resultó.
#
#   CrypticSynchronizer.call(user: Current.user)  # desde el backend
#   CrypticSynchronizer.call                      # desde los seeds o la consola
#   CrypticSynchronizer.call(url: "http://localhost:8000/v1/cryptics_with_errors.json")
#
# Reglas (enunciado, «Reglas de la sincronización»):
# 1. GET a la URL configurada con timeout de 10 s. Si falla la red o el JSON no parsea,
#    no se toca nada y se informa el error.
# 2. Si la versión es la de la última sincronización exitosa: «Sin cambios».
# 3. Cada críptico se identifica por su id de la fuente: si no existe se crea, si cambió se actualiza.
# 4. Un críptico inválido se saltea y se informa con su id y el motivo. Los demás se procesan igual.
# 5. Un críptico que ya no viene en la fuente no se borra: se desactiva.
# 6. Cada sincronización queda registrada (Synchronization).
class CrypticSynchronizer
  TIMEOUT_SECONDS = 10

  # Todo lo que puede salir mal al conectarse: DNS, conexión rechazada, timeout, SSL, ...
  NETWORK_ERRORS = [
    Timeout::Error, SocketError, SystemCallError, IOError,
    OpenSSL::SSL::SSLError, Net::HTTPBadResponse, Net::ProtocolError
  ].freeze

  # No se pudo traer o leer el catálogo. El mensaje es para mostrarle al admin.
  class FetchError < StandardError; end

  def self.call(...)
    new(...).call
  end

  def initialize(user: nil, url: Setting.current.cryptics_source_url)
    @user = user
    @url = url
  end

  def call
    catalog = fetch_catalog
    version = catalog["version"]

    if version == Synchronization.last_successful_version
      record!(:unchanged, version: version)
    else
      record!(:success, version: version, **import(catalog))
    end
  rescue FetchError => error
    record!(:failed, error_message: error.message)
  rescue ActiveRecord::ActiveRecordError => error
    # Error inesperado al guardar: la transacción de import ya deshizo todo.
    record!(:failed, error_message: "Error al guardar los crípticos: #{error.message}")
  end

  private
    attr_reader :user, :url

    # --- 1. Traer el catálogo ---

    def fetch_catalog
      parse(download)
    end

    def download
      uri = URI.parse(url)
      raise FetchError, "La URL de la fuente tiene que empezar con http:// o https://." unless uri.is_a?(URI::HTTP)

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                 open_timeout: TIMEOUT_SECONDS, read_timeout: TIMEOUT_SECONDS) do |http|
        http.get(uri.request_uri)
      end
      raise FetchError, "La fuente respondió con error HTTP #{response.code}." unless response.is_a?(Net::HTTPSuccess)

      response.body.to_s.dup.force_encoding(Encoding::UTF_8)
    rescue URI::InvalidURIError
      raise FetchError, "La URL de la fuente no es válida."
    rescue *NETWORK_ERRORS => error
      raise FetchError, "No se pudo conectar con la fuente (#{error.class}: #{error.message})."
    end

    def parse(body)
      catalog = JSON.parse(body)

      unless catalog.is_a?(Hash) && catalog["version"].present? && catalog["cripticos"].is_a?(Array)
        raise FetchError, "El JSON no tiene el formato del catálogo (faltan «version» o «cripticos»)."
      end
      # Un catálogo vacío desactivaría todo: lo tratamos como un error de la fuente.
      raise FetchError, "El catálogo no trae ningún críptico." if catalog["cripticos"].empty?

      catalog
    rescue JSON::ParserError
      raise FetchError, "La respuesta de la fuente no es un JSON válido."
    end

    # --- 3, 4 y 5. Crear, actualizar, rechazar y desactivar ---

    # Todo en una transacción: si algo explota a la mitad, no queda el catálogo a medias.
    def import(catalog)
      @counts = { created_count: 0, updated_count: 0, deactivated_count: 0 }
      @rejections = []
      seen_ids = []
      origin = catalog["fuente"].presence || URI.parse(url).host

      ActiveRecord::Base.transaction do
        catalog["cripticos"].each do |data|
          id = data.is_a?(Hash) ? data["id"].to_s.strip : ""

          if id.empty?
            reject("(sin id)", "El críptico no tiene id.")
          elsif seen_ids.include?(id)
            reject(id, "El id está repetido en el catálogo: se usó el primero.")
          else
            seen_ids << id
            import_one(id, data, origin)
          end
        end

        @counts[:deactivated_count] = deactivate_missing(seen_ids)
      end

      @counts.merge(rejected_count: @rejections.size, rejections: @rejections)
    end

    def import_one(id, data, origin)
      cryptic = Cryptic.find_or_initialize_by(source_id: id)
      cryptic.assign_attributes(attributes_from(data, origin))

      reasons = rejection_reasons(cryptic, data)
      return reject(id, reasons.to_sentence) if reasons.any?

      # Volvió a la fuente: si lo había desactivado la sincronización, se reactiva.
      cryptic.assign_attributes(active: true, deactivated_by_sync: false) if cryptic.deactivated_by_sync?

      if cryptic.new_record?
        cryptic.save!
        @counts[:created_count] += 1
      elsif cryptic.changed?
        cryptic.save!
        @counts[:updated_count] += 1
      end
    end

    # Del JSON de la API (en castellano) a las columnas del modelo (en inglés).
    # No se toca «active»: si un admin desactivó un críptico a mano, sigue desactivado
    # (solo se reactivan los que desactivó la sincronización, ver import_one).
    def attributes_from(data, origin)
      {
        statement: data["enunciado"],
        enumeration: data["enumeracion"],
        answer: data["respuesta"],
        definitions: data["definiciones"],
        indicators: data["indicadores"],
        material: data["material"],
        cryptic_type: cryptic_types[data["tipo"]],
        difficulty: difficulties[data["dificultad"]],
        help_text: data["ayuda"],
        explanation: data["explicacion"],
        author: data["autor"],
        origin: origin
      }
    end

    # Usa las validaciones del modelo Cryptic. Para tipo y dificultad desconocidos
    # cambia el genérico «tiene que existir» por un mensaje que dice qué valor vino.
    def rejection_reasons(cryptic, data)
      cryptic.validate

      { cryptic_type: "tipo", difficulty: "dificultad" }.each do |attribute, field|
        next unless cryptic.public_send(attribute).nil? && data[field].present?

        cryptic.errors.delete(attribute)
        cryptic.errors.add(attribute, "«#{data[field]}» no es un valor válido")
      end

      cryptic.errors.full_messages
    end

    def reject(id, reason)
      @rejections << { "id" => id, "reason" => reason }
    end

    # Los que ya no vienen en la fuente se desactivan (pueden tener partidas jugadas).
    # Quedan marcados para reactivarlos si vuelven a aparecer.
    def deactivate_missing(seen_ids)
      Cryptic.active.where.not(source_id: seen_ids)
             .update_all(active: false, deactivated_by_sync: true, updated_at: Time.current)
    end

    # --- 6. Registrar ---

    def record!(status, **attributes)
      Synchronization.create!(user: user, source_url: url, status: status, **attributes)
    end

    # Se cargan una sola vez, no una consulta por críptico.
    def cryptic_types
      @cryptic_types ||= CrypticType.all.index_by(&:key)
    end

    def difficulties
      @difficulties ||= Difficulty.all.index_by(&:key)
    end
end
