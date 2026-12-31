/// Cuánto dibujar según el aparato. Los módulos visuales leen estos valores; nadie más decide por plataforma.
enum QualityTier { low, medium, high }

class Quality {
  const Quality._(
    this.tier, {
    required this.shadowResolution,
    required this.shadowCascades,
    required this.shadowDistance,
    required this.renderScale,
    required this.maxPixelRatio,
    required this.particles,
    required this.viewDistance,
    required this.landDistance,
    required this.groundSize,
  });

  final QualityTier tier;

  /// 0 = sin sombras proyectadas.
  final int shadowResolution, shadowCascades;
  final double shadowDistance, renderScale, maxPixelRatio;

  /// Fracción de partículas y plantas pequeñas, 0..1.
  final double particles;

  /// Distancia a la que los vecinos y adornos pequeños dejan de dibujarse.
  final double viewDistance;

  /// Metros desde la costa de un mundo a los que se deja de dibujar su detalle: más lejos, solo la silueta.
  final double landDistance;

  /// Lado mayor de la textura del suelo, en píxeles.
  final int groundSize;

  static const low = Quality._(
    QualityTier.low,
    shadowResolution: 0,
    shadowCascades: 1,
    shadowDistance: 0,
    renderScale: 1,
    maxPixelRatio: 2,
    particles: 0.4,
    viewDistance: 45,
    landDistance: 30,
    groundSize: 1400,
  );
  static const medium = Quality._(
    QualityTier.medium,
    shadowResolution: 1024,
    shadowCascades: 2,
    shadowDistance: 45,
    renderScale: 1,
    maxPixelRatio: 1.5,
    particles: 0.7,
    viewDistance: 60,
    landDistance: 60,
    groundSize: 2800,
  );
  static const high = Quality._(
    QualityTier.high,
    shadowResolution: 2048,
    shadowCascades: 2,
    shadowDistance: 70,
    renderScale: 1,
    maxPixelRatio: 2,
    particles: 1,
    viewDistance: 80,
    landDistance: 96,
    groundSize: 2800,
  );
  static Quality of(QualityTier t) => switch (t) {
    QualityTier.low => low,
    QualityTier.medium => medium,
    QualityTier.high => high,
  };
}
