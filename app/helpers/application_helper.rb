module ApplicationHelper
  # Enumeración de un texto, como la de un críptico: las letras de cada palabra.
  # Cuenta igual que el catálogo (TextNormalizer): las tildes no suman y la ñ es una letra.
  #
  #   enumeration_for("Mi racha")            # => "(2, 5)"
  #   enumeration_for("Tabla de posiciones") # => "(5, 2, 10)"
  def enumeration_for(text)
    "(#{TextNormalizer.words(text).map(&:length).join(", ")})"
  end
end
