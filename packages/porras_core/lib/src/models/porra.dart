import 'valor.dart';

enum EstadoPorra { abierta, finalizada }

class Miembro {
  final String uid;
  final String nombre;
  final bool admin;

  const Miembro({required this.uid, required this.nombre, this.admin = false});

  Map<String, dynamic> toMap() => {'nombre': nombre, 'admin': admin};

  factory Miembro.fromMap(String uid, Map<String, dynamic> m) => Miembro(
        uid: uid,
        nombre: m['nombre'] as String,
        admin: m['admin'] as bool? ?? false,
      );
}

/// Documento: porras/{porraId}
class Porra {
  final String id;
  final String nombre;
  final String? descripcion;
  final String codigoInvitacion;
  final DateTime creada;
  final EstadoPorra estado;

  /// uid -> datos del miembro.
  final Map<String, Miembro> miembros;

  /// uid -> puntos totales. Se actualiza al resolver cada pregunta
  /// para pintar la clasificación sin leer todas las apuestas.
  final Map<String, int> puntos;

  const Porra({
    required this.id,
    required this.nombre,
    required this.codigoInvitacion,
    required this.creada,
    required this.miembros,
    this.descripcion,
    this.estado = EstadoPorra.abierta,
    this.puntos = const {},
  });

  /// Lista plana de uids: permite consultas `array-contains` y reglas
  /// de seguridad sencillas (request.auth.uid in resource.data.uids).
  List<String> get uids => miembros.keys.toList();
  List<String> get admins =>
      [for (final m in miembros.values) if (m.admin) m.uid];

  bool esAdmin(String uid) => miembros[uid]?.admin ?? false;

  /// Clasificación ordenada de mayor a menor puntuación.
  List<(Miembro, int)> get clasificacion {
    final lista = [
      for (final m in miembros.values) (m, puntos[m.uid] ?? 0),
    ];
    lista.sort((a, b) => b.$2.compareTo(a.$2));
    return lista;
  }

  Map<String, dynamic> toMap() => {
        'nombre': nombre,
        'descripcion': descripcion,
        'codigoInvitacion': codigoInvitacion,
        'creada': creada,
        'estado': estado.name,
        'miembros': miembros.map((k, v) => MapEntry(k, v.toMap())),
        'uids': uids,
        'admins': admins,
        'puntos': puntos,
      };

  factory Porra.fromMap(String id, Map<String, dynamic> m) => Porra(
        id: id,
        nombre: m['nombre'] as String,
        descripcion: m['descripcion'] as String?,
        codigoInvitacion: m['codigoInvitacion'] as String,
        creada: leerFecha(m['creada']),
        estado: EstadoPorra.values.byName(m['estado'] as String? ?? 'abierta'),
        miembros: (m['miembros'] as Map? ?? const {}).map(
          (k, v) => MapEntry(
            k as String,
            Miembro.fromMap(k, Map<String, dynamic>.from(v as Map)),
          ),
        ),
        puntos: (m['puntos'] as Map? ?? const {})
            .map((k, v) => MapEntry(k as String, (v as num).toInt())),
      );
}
