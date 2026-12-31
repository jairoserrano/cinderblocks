/// Del rapto de Stella al final.
enum SagaStep {
  /// Aún no ha pasado.
  espera,

  /// Stella está en lo alto del observatorio, y Alba, hechizada, la vigila.
  luna,

  /// Stella está libre: faltan la Cumbre, el Nido y la víbora.
  camino,

  /// Todo a salvo: el mundo queda abierto para jugar.
  libre,
}
