require "digest"

# El críptico del día (#28): el mismo para todos los jugadores, elegido de forma
# determinística a partir de la fecha. Vale el doble (ScoreCalculator, daily: true).
#
#   DailyCryptic.today                          # => #<Cryptic cr-017> (el de hoy)
#   DailyCryptic.daily?(cryptic)                # => true si es el de hoy
#   DailyCryptic.daily?(cryptic, game_date)     # => si fue el del día de esa fecha
#   DailyCryptic.preview(Date.current + 1)      # => el que saldría mañana (no se guarda)
#
# Cómo se elige (DailyCryptic.pick):
#   1. Candidatos: crípticos activos con daily_eligible, ordenados por su id de la fuente.
#   2. Se calcula el SHA-256 de la fecha ("2026-12-02") y se lo toma como un número enorme.
#   3. número % cantidad de candidatos = la posición del elegido.
#   La misma fecha da siempre el mismo número, así que todos ven el mismo críptico,
#   sin guardar nada en la sesión de nadie. El hash «mezcla»: días seguidos no dan
#   crípticos seguidos de la lista.
#
# El de hoy se guarda en la tabla daily_cryptics la primera vez que se pide.
# Así no cambia en el medio del día aunque se sincronice el catálogo (si cambia la
# cantidad de candidatos, el % daría otro). Solo se vuelve a elegir si un admin
# desactivó el críptico del día: uno desactivado no se puede jugar.
class DailyCryptic < ApplicationRecord
  belongs_to :cryptic

  validates :date, presence: true, uniqueness: true

  def self.today
    date = Date.current
    record = find_by(date: date)
    return record.cryptic if record&.cryptic&.active?

    cryptic = pick(date)
    return unless cryptic # no hay ningún críptico elegible

    record ? record.update!(cryptic: cryptic) : create!(date: date, cryptic: cryptic)
    cryptic
  rescue ActiveRecord::RecordNotUnique
    # Dos jugadores entraron en el mismo instante y los dos intentaron guardarlo:
    # el índice único dejó pasar a uno solo. Se usa el que quedó guardado.
    find_by!(date: date).cryptic
  end

  # ¿Ese críptico fue (o es) el del día en esa fecha? Para saber si la partida vale el doble.
  def self.daily?(cryptic, date = Date.current)
    return false if cryptic.nil?
    return today == cryptic if date == Date.current

    exists?(date: date, cryptic: cryptic)
  end

  # El que saldría en esa fecha con el catálogo de ahora. No guarda nada.
  def self.preview(date)
    pick(date)
  end

  def self.pick(date)
    candidates = Cryptic.active.daily_eligible.order(:source_id).to_a
    return if candidates.empty?

    candidates[index_for(date, candidates.size)]
  end

  def self.index_for(date, size)
    Digest::SHA256.hexdigest(date.iso8601).to_i(16) % size
  end
end
