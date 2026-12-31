import 'dart:math' as math;
import 'dart:typed_data';

/// Muestras por segundo de todo lo que se calcula.
const soundRate = 22050;

/// Sube o baja el conjunto hasta que lo más fuerte llegue a [peak].
void normalize(Float64List mix, double peak) {
  var top = 1e-9;
  for (final v in mix) {
    top = math.max(top, v.abs());
  }
  final k = peak / top;
  for (var i = 0; i < mix.length; i++) {
    mix[i] *= k;
  }
}

/// Un .wav mono de 16 bits.
Uint8List encodeWav(Float64List mix) {
  final out = ByteData(44 + mix.length * 2);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      out.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  out.setUint32(4, 36 + mix.length * 2, Endian.little);
  ascii(8, 'WAVEfmt ');
  out
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, soundRate, Endian.little)
    ..setUint32(28, soundRate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  out.setUint32(40, mix.length * 2, Endian.little);
  for (var i = 0; i < mix.length; i++) {
    out.setInt16(44 + i * 2, (mix[i].clamp(-1.0, 1.0) * 32767).round(), Endian.little);
  }
  return out.buffer.asUint8List();
}
