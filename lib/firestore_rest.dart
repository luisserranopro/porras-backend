// Cliente mínimo de la API REST de Cloud Firestore con una cuenta de servicio.
//
// Se usa la API REST (y no un SDK) porque desde fuera de Firebase, y sin el
// plan Blaze, es lo más sencillo: basta un token OAuth de la cuenta de servicio.
// La cuenta de servicio NO pasa por las reglas de seguridad: tiene acceso total.

import 'dart:convert';

import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;

class Firestore {
  final http.Client _http;
  final String proyecto;

  Firestore._(this._http, this.proyecto);

  /// [json] es el contenido del archivo de clave de la cuenta de servicio.
  static Future<Firestore> conCuentaDeServicio(String json) async {
    final datos = jsonDecode(json) as Map<String, dynamic>;
    final cliente = await clientViaServiceAccount(
      ServiceAccountCredentials.fromJson(datos),
      const ['https://www.googleapis.com/auth/datastore'],
    );
    return Firestore._(cliente, datos['project_id'] as String);
  }

  void cerrar() => _http.close();

  String get raiz => 'projects/$proyecto/databases/(default)/documents';
  String get _base => 'https://firestore.googleapis.com/v1/$raiz';

  /// Nombre completo de un documento a partir de su ruta (p. ej. "partidos/123").
  String nombre(String ruta) => '$raiz/$ruta';

  /// Lee varios documentos de una vez. Devuelve ruta -> datos (o null si no existe).
  Future<Map<String, Map<String, dynamic>?>> leerVarios(List<String> rutas) async {
    final resultado = <String, Map<String, dynamic>?>{};
    for (var i = 0; i < rutas.length; i += 100) {
      final lote = rutas.sublist(i, i + 100 > rutas.length ? rutas.length : i + 100);
      final r = await _post(':batchGet', {
        'documents': [for (final ruta in lote) nombre(ruta)],
      });
      for (final e in jsonDecode(r) as List) {
        final m = e as Map<String, dynamic>;
        if (m['found'] != null) {
          final doc = m['found'] as Map<String, dynamic>;
          resultado[_ruta(doc['name'] as String)] = decodificarCampos(doc['fields']);
        } else if (m['missing'] != null) {
          resultado[_ruta(m['missing'] as String)] = null;
        }
      }
    }
    return resultado;
  }

  /// Lista todos los documentos de una subcolección: ruta -> datos.
  Future<Map<String, Map<String, dynamic>>> listar(String rutaColeccion) async {
    final docs = <String, Map<String, dynamic>>{};
    String? pagina;
    do {
      final uri = Uri.parse('$_base/$rutaColeccion').replace(queryParameters: {
        'pageSize': '300',
        if (pagina != null) 'pageToken': pagina,
      });
      final r = await _comprobar(await _http.get(uri));
      final m = jsonDecode(r) as Map<String, dynamic>;
      for (final d in (m['documents'] as List? ?? const [])) {
        final doc = d as Map<String, dynamic>;
        docs[_ruta(doc['name'] as String)] = decodificarCampos(doc['fields']);
      }
      pagina = m['nextPageToken'] as String?;
    } while (pagina != null);
    return docs;
  }

  /// Busca en TODAS las subcolecciones llamadas [coleccion] los documentos
  /// con [campo] == [valor] (consulta de grupo de colecciones).
  Future<Map<String, Map<String, dynamic>>> buscarEnGrupo(
      String coleccion, String campo, Object valor) async {
    final r = await _post(':runQuery', {
      'structuredQuery': {
        'from': [
          {'collectionId': coleccion, 'allDescendants': true}
        ],
        'where': {
          'fieldFilter': {
            'field': {'fieldPath': campo},
            'op': 'EQUAL',
            'value': codificarValor(valor),
          }
        },
      }
    });
    final docs = <String, Map<String, dynamic>>{};
    for (final e in jsonDecode(r) as List) {
      final doc = (e as Map<String, dynamic>)['document'] as Map<String, dynamic>?;
      if (doc != null) docs[_ruta(doc['name'] as String)] = decodificarCampos(doc['fields']);
    }
    return docs;
  }

  /// Escribe varios cambios de forma atómica (máx. 500 por llamada).
  Future<void> confirmar(List<Escritura> escrituras) async {
    for (var i = 0; i < escrituras.length; i += 500) {
      final lote = escrituras.sublist(i, i + 500 > escrituras.length ? escrituras.length : i + 500);
      await _post(':commit', {
        'writes': [for (final e in lote) e._json(this)],
      });
    }
  }

  String _ruta(String nombreCompleto) => nombreCompleto.substring(raiz.length + 1);

  Future<String> _post(String metodo, Object cuerpo) async => _comprobar(await _http.post(
        Uri.parse('$_base$metodo'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode(cuerpo),
      ));

  Future<String> _comprobar(http.Response r) async {
    if (r.statusCode >= 300) {
      throw Exception('Firestore ${r.request?.url.path}: ${r.statusCode} ${r.body}');
    }
    return r.body;
  }
}

/// Un cambio dentro de [Firestore.confirmar].
sealed class Escritura {
  const Escritura();
  Map<String, dynamic> _json(Firestore f);
}

/// Crea o actualiza los campos indicados (los demás campos no se tocan).
/// Las claves pueden ser rutas con puntos ("resultado", "puntos").
class Actualizar extends Escritura {
  final String ruta;
  final Map<String, dynamic> campos;
  const Actualizar(this.ruta, this.campos);

  @override
  Map<String, dynamic> _json(Firestore f) => {
        'update': {'name': f.nombre(ruta), 'fields': codificarCampos(campos)},
        'updateMask': {'fieldPaths': campos.keys.toList()},
      };
}

/// Suma [cantidades] a campos numéricos (p. ej. {"puntos.uid1": 3}).
class Incrementar extends Escritura {
  final String ruta;
  final Map<String, int> cantidades;
  const Incrementar(this.ruta, this.cantidades);

  @override
  Map<String, dynamic> _json(Firestore f) => {
        'transform': {
          'document': f.nombre(ruta),
          'fieldTransforms': [
            for (final e in cantidades.entries)
              {
                'fieldPath': rutaDeCampo(e.key),
                'increment': {'integerValue': '${e.value}'},
              }
          ],
        },
      };
}

/// En las rutas de campo, cada parte que no sea un identificador simple
/// (p. ej. un uid con guiones) va entre comillas invertidas.
String rutaDeCampo(String ruta) => ruta
    .split('.')
    .map((p) => RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(p) ? p : '`$p`')
    .join('.');

// ---------------------------------------------------------------------------
// Conversión entre Map de Dart y el formato de valores de Firestore
// ---------------------------------------------------------------------------

Map<String, dynamic> codificarCampos(Map<String, dynamic> m) =>
    m.map((k, v) => MapEntry(k, codificarValor(v)));

Map<String, dynamic> codificarValor(Object? v) => switch (v) {
      null => {'nullValue': null},
      bool b => {'booleanValue': b},
      int i => {'integerValue': '$i'},
      double d => {'doubleValue': d},
      String s => {'stringValue': s},
      DateTime t => {'timestampValue': t.toUtc().toIso8601String()},
      List l => {
          'arrayValue': {'values': [for (final e in l) codificarValor(e)]}
        },
      Map m => {
          'mapValue': {'fields': codificarCampos(Map<String, dynamic>.from(m))}
        },
      _ => throw ArgumentError('Tipo no admitido en Firestore: ${v.runtimeType}'),
    };

Map<String, dynamic> decodificarCampos(Object? campos) =>
    (campos as Map<String, dynamic>? ?? const {})
        .map((k, v) => MapEntry(k, decodificarValor(v as Map<String, dynamic>)));

Object? decodificarValor(Map<String, dynamic> v) {
  if (v.containsKey('nullValue')) return null;
  if (v.containsKey('booleanValue')) return v['booleanValue'] as bool;
  if (v.containsKey('integerValue')) return int.parse('${v['integerValue']}');
  if (v.containsKey('doubleValue')) return (v['doubleValue'] as num).toDouble();
  if (v.containsKey('stringValue')) return v['stringValue'] as String;
  if (v.containsKey('timestampValue')) return DateTime.parse(v['timestampValue'] as String);
  if (v.containsKey('arrayValue')) {
    return [
      for (final e in ((v['arrayValue'] as Map)['values'] as List? ?? const []))
        decodificarValor(e as Map<String, dynamic>)
    ];
  }
  if (v.containsKey('mapValue')) return decodificarCampos((v['mapValue'] as Map)['fields']);
  throw ArgumentError('Valor de Firestore no admitido: $v');
}
