# Cómo se juega: qué es un críptico, sus partes, los tipos, cómo es una partida, las
# pistas, el puntaje y la racha. Es pública (no pide jugador).
#
# Los números del puntaje salen de la configuración que edita el admin (puntos por tipo,
# multiplicadores) y de ScoreCalculator, no están escritos en la vista: si cambian, la
# página cambia con ellos.
class InstructionsController < ApplicationController
  allow_unauthenticated_access

  def show
    # Todos los tipos se explican siempre; lo que se oculta, si se parece a un críptico
    # activo, es solo el ejemplo (HowToPlayExample.visible).
    @examples = HowToPlayExample.all
    visible = HowToPlayExample.visible
    @visible_examples = visible
    @visible_types = visible.to_set(&:type_key)
    @parts_example = visible.find { |example| example.type_key == "anagrama" } ||
                     visible.find { |example| example.indicators.any? && example.material.any? }
    @steps_example = visible.find { |example| example.type_key == "contenedor" }
    @cryptic_types = CrypticType.order(:name)
    @difficulties = Difficulty.ordered
    @score_example = score_example
  end

  private
    # El ejemplo del enunciado: un críptico medio de un tipo que vale 100 puntos,
    # resuelto en 240 segundos con 1 pista y 4 días de racha (con los valores
    # iniciales da 144). Se calcula con la configuración actual.
    def score_example
      medio = Difficulty.find_by(key: "medio") or return

      ScoreCalculator.new(cryptic_type: CrypticType.new(points: 100), difficulty: medio,
                          elapsed_seconds: 240, hints_used: 1, streak_days: 4)
    end
end
