import 'valor.dart';

/// Estado de un partido según football-data.org.
enum EstadoPartido {
  programado, // SCHEDULED, TIMED
  enJuego, // IN_PLAY, PAUSED
  terminado, // FINISHED, AWARDED
  aplazado, // POSTPONED, SUSPENDED
  cancelado; // CANCELLED

  static EstadoPartido deFootballData(String s) => switch (s) {
        'IN_PLAY' || 'PAUSED' || 'LIVE' => enJuego,
        'FINISHED' || 'AWARDED' => terminado,
        'POSTPONED' || 'SUSPENDED' => aplazado,
        'CANCELLED' => cancelado,
        _ => programado,
      };
}

/// Documento: partidos/{id}. Lo escribe SOLO el script de sincronización
/// (bin/sincronizar.dart); la app solo lo lee.
class Partido {
  /// Id del partido en football-data.org.
  final String id;
  final String competicion; // código: PD, CL…
  final String nombreCompeticion;
  final int? jornada;
  final String local;
  final String visitante;
  final String? escudoLocal;
  final String? escudoVisitante;
  final DateTime inicio;
  final EstadoPartido estado;
  final int? golesLocal;
  final int? golesVisitante;

  /// true cuando el script ya ha resuelto las preguntas enlazadas.
  final bool procesado;

  const Partido({
    required this.id,
    required this.competicion,
    required this.nombreCompeticion,
    required this.local,
    required this.visitante,
    required this.inicio,
    required this.estado,
    this.jornada,
    this.escudoLocal,
    this.escudoVisitante,
    this.golesLocal,
    this.golesVisitante,
    this.procesado = false,
  });

  String get titulo => '$local - $visitante';

  /// Resultado final, solo si el partido ha terminado.
  ValorMarcador? get resultado =>
      estado == EstadoPartido.terminado && golesLocal != null && golesVisitante != null
          ? ValorMarcador(local: golesLocal!, visitante: golesVisitante!)
          : null;

  /// Crea el partido a partir de un elemento de `matches` de la API v4.
  ///
  /// Para la porra cuenta el resultado de los 90 minutos (`regularTime`)
  /// cuando hay prórroga o penaltis; si no, el resultado final.
  factory Partido.deFootballData(Map<String, dynamic> m, {String? competicion}) {
    final comp = (m['competition'] as Map?) ?? const {};
    final casa = m['homeTeam'] as Map;
    final fuera = m['awayTeam'] as Map;
    final score = (m['score'] as Map?) ?? const {};
    final marcador = (score['regularTime'] ?? score['fullTime']) as Map?;
    String nombre(Map e) => (e['shortName'] ?? e['name'] ?? '¿?') as String;
    return Partido(
      id: '${m['id']}',
      competicion: (comp['code'] ?? competicion ?? '') as String,
      nombreCompeticion: (comp['name'] ?? competicion ?? '') as String,
      jornada: (m['matchday'] as num?)?.toInt(),
      local: nombre(casa),
      visitante: nombre(fuera),
      escudoLocal: casa['crest'] as String?,
      escudoVisitante: fuera['crest'] as String?,
      inicio: DateTime.parse(m['utcDate'] as String),
      estado: EstadoPartido.deFootballData(m['status'] as String? ?? ''),
      golesLocal: (marcador?['home'] as num?)?.toInt(),
      golesVisitante: (marcador?['away'] as num?)?.toInt(),
    );
  }

  /// No incluye [procesado]: ese campo solo lo cambia el script al resolver,
  /// para que la sincronización normal no lo pise.
  Map<String, dynamic> toMap() => {
        'competicion': competicion,
        'nombreCompeticion': nombreCompeticion,
        'jornada': jornada,
        'local': local,
        'visitante': visitante,
        'escudoLocal': escudoLocal,
        'escudoVisitante': escudoVisitante,
        'inicio': inicio,
        'estado': estado.name,
        'golesLocal': golesLocal,
        'golesVisitante': golesVisitante,
      };

  factory Partido.fromMap(String id, Map<String, dynamic> m) => Partido(
        id: id,
        competicion: m['competicion'] as String? ?? '',
        nombreCompeticion: m['nombreCompeticion'] as String? ?? '',
        jornada: (m['jornada'] as num?)?.toInt(),
        local: m['local'] as String,
        visitante: m['visitante'] as String,
        escudoLocal: m['escudoLocal'] as String?,
        escudoVisitante: m['escudoVisitante'] as String?,
        inicio: leerFecha(m['inicio']),
        estado: EstadoPartido.values.byName(m['estado'] as String? ?? 'programado'),
        golesLocal: (m['golesLocal'] as num?)?.toInt(),
        golesVisitante: (m['golesVisitante'] as num?)?.toInt(),
        procesado: m['procesado'] as bool? ?? false,
      );
}
