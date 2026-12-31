import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// Arma un mensaje byte a byte, en orden de red. Los textos van en UTF-8 con su longitud delante.
class WireWriter {
  Uint8List _bytes = Uint8List(64);
  late ByteData _data = ByteData.sublistView(_bytes);
  int _at = 0;

  int _grow(int n) {
    if (_at + n > _bytes.length) {
      _bytes = Uint8List(math.max(_bytes.length * 2, _at + n))..setRange(0, _at, _bytes);
      _data = ByteData.sublistView(_bytes);
    }
    final at = _at;
    _at += n;
    return at;
  }

  // El sitio se pide antes de tocar [_data]: al crecer cambia.
  void u8(int v) {
    final at = _grow(1);
    _data.setUint8(at, v);
  }

  void i16(int v) {
    final at = _grow(2);
    _data.setInt16(at, v);
  }

  void u16(int v) {
    final at = _grow(2);
    _data.setUint16(at, v);
  }

  void u32(int v) {
    final at = _grow(4);
    _data.setUint32(at, v);
  }

  void f32(double v) {
    final at = _grow(4);
    _data.setFloat32(at, v);
  }

  void f64(double v) {
    final at = _grow(8);
    _data.setFloat64(at, v);
  }

  void flag(bool v) => u8(v ? 1 : 0);

  void json(Object? v) {
    final text = utf8.encode(jsonEncode(v));
    u32(text.length);
    final at = _grow(text.length);
    _bytes.setRange(at, at + text.length, text);
  }

  Uint8List take() => Uint8List.sublistView(_bytes, 0, _at);
}

/// Lee lo que escribió [WireWriter]. Todo lo que no cuadre lanza [FormatException]: de la red no se fía nadie.
class WireReader {
  WireReader(this._bytes) : _data = ByteData.sublistView(_bytes);
  final Uint8List _bytes;
  final ByteData _data;
  int _at = 0;

  int _take(int n) {
    if (n < 0 || _at + n > _bytes.length) throw const FormatException('mensaje cortado');
    final at = _at;
    _at += n;
    return at;
  }

  bool get done => _at == _bytes.length;
  int u8() => _data.getUint8(_take(1));
  int i16() => _data.getInt16(_take(2));
  int u16() => _data.getUint16(_take(2));
  int u32() => _data.getUint32(_take(4));
  bool flag() => u8() != 0;
  double f32() => _finite(_data.getFloat32(_take(4)));
  double f64() => _finite(_data.getFloat64(_take(8)));

  static double _finite(double v) => v.isFinite ? v : throw const FormatException('número imposible');

  Object? json() {
    final n = u32(), at = _take(n);
    return jsonDecode(utf8.decode(Uint8List.sublistView(_bytes, at, at + n)));
  }
}

/// Corta el chorro de la conexión en mensajes: cuatro bytes de longitud y el contenido.
class FrameReader {
  FrameReader(this.max);

  /// Lo más largo que se acepta, para que nadie llene la memoria.
  final int max;
  final _head = Uint8List(4);
  Uint8List? _body;
  int _have = 0;

  static Uint8List wrap(Uint8List body) => Uint8List(4 + body.length)
    ..buffer.asByteData().setUint32(0, body.length)
    ..setRange(4, 4 + body.length, body);

  void add(Uint8List chunk, void Function(Uint8List body) onFrame) {
    var at = 0;
    while (at < chunk.length) {
      final into = _body ?? _head, n = math.min(into.length - _have, chunk.length - at);
      into.setRange(_have, _have + n, chunk, at);
      _have += n;
      at += n;
      if (_have < into.length) return;
      _have = 0;
      if (_body == null) {
        final size = ByteData.sublistView(_head).getUint32(0);
        if (size == 0 || size > max) throw const FormatException('mensaje demasiado largo');
        _body = Uint8List(size);
      } else {
        _body = null;
        onFrame(into);
      }
    }
  }
}
