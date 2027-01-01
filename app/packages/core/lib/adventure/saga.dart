/// Del rapto de Stella al final.
enum SagaStep {
  /// Aún no ha pasado.
  espera,

  /// Stella está en lo alto del observatorio, y Sisi, hechizada, duerme alrededor de la luna.
  luna,

  /// Stella está libre: faltan la Cumbre, la cueva y la bruja.
  camino,

  /// Todo a salvo: el mundo queda abierto para jugar.
  libre,
}
