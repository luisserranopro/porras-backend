import 'reglas.dart';
import 'valor.dart';

enum TipoPregunta { marcador, opcion, sino, numero, fecha, ranking }

/// De dónde sale el resultado: lo escribe el admin o llega de la API.
enum FuenteResultado { manual, api }

class Opcion {
  final String id;
  final String texto;

  const Opcion(this.id, this.texto);

  static const si = Opcion('si', 'Sí');
  static const no = Opcion('no', 'No');

  Map<String, dynamic> toMap() => {'id': id, 'texto': texto};

  factory Opcion.fromMap(Map<String, dynamic> m) =>
      Opcion(m['id'] as String, m['texto'] as String);
}

/// Documento: porras/{porraId}/preguntas/{preguntaId}
class Pregunta {
  final String id;
  final TipoPregunta tipo;
  final String enunciado;
  final int orden;

  /// A partir de aquí no se aceptan apuestas y se ven las de todos.
  final DateTime cierre;
  final Reglas reglas;

  /// Opciones para opcion / sino / ranking.
  final List<Opcion> opciones;

  /// Solo marcador.
  final String? equipoLocal;
  final String? equipoVisitante;

  /// Solo número: "kg", "goles", "minutos"… (para mostrar).
  final String? unidad;

  /// Solo ranking: cuántos puestos se apuestan (p. ej. podio = 3).
  final int? puestos;

  final FuenteResultado fuente;

  /// Id del partido en la API cuando [fuente] es api.
  final String? partidoId;

  /// Null hasta que se resuelve.
  final Valor? resultado;

  Pregunta({
    required this.id,
    required this.tipo,
    required this.enunciado,
    required this.cierre,
    required this.reglas,
    this.orden = 0,
    this.opciones = const [],
    this.equipoLocal,
    this.equipoVisitante,
    this.unidad,
    this.puestos,
    this.fuente = FuenteResultado.manual,
    this.partidoId,
    this.resultado,
  }) {
    final error = validar();
    if (error != null) throw ArgumentError(error);
  }

  bool get resuelta => resultado != null;
  bool abierta([DateTime? ahora]) => (ahora ?? DateTime.now()).isBefore(cierre);

  /// Comprueba que reglas, opciones y resultado encajan con el tipo.
  String? validar() {
    final reglasOk = switch (tipo) {
      TipoPregunta.marcador => reglas is ReglasMarcador,
      TipoPregunta.opcion || TipoPregunta.sino => reglas is ReglasOpcion,
      TipoPregunta.numero => reglas is ReglasNumero,
      TipoPregunta.fecha => reglas is ReglasFecha,
      TipoPregunta.ranking => reglas is ReglasRanking,
    };
    if (!reglasOk) return 'Las reglas no corresponden al tipo ${tipo.name}';

    if ((tipo == TipoPregunta.opcion || tipo == TipoPregunta.ranking) &&
        opciones.length < 2) {
      return 'Hacen falta al menos 2 opciones';
    }
    if (tipo == TipoPregunta.ranking &&
        (puestos == null || puestos! < 1 || puestos! > opciones.length)) {
      return 'Número de puestos no válido';
    }
    if (resultado != null && !valorValido(resultado!)) {
      return 'El resultado no corresponde al tipo ${tipo.name}';
    }
    return null;
  }

  /// Sirve para validar tanto apuestas como resultados.
  bool valorValido(Valor v) {
    final ids = opcionesEfectivas.map((o) => o.id).toSet();
    return switch ((tipo, v)) {
      (TipoPregunta.marcador, ValorMarcador()) => true,
      (TipoPregunta.opcion || TipoPregunta.sino, ValorOpcion(:final opcionId)) =>
        ids.contains(opcionId),
      (TipoPregunta.numero, ValorNumero()) => true,
      (TipoPregunta.fecha, ValorFecha()) => true,
      (TipoPregunta.ranking, ValorRanking(:final orden)) =>
        orden.length == puestos &&
            orden.toSet().length == orden.length &&
            orden.every(ids.contains),
      _ => false,
    };
  }

  /// En sí/no las opciones son siempre las mismas.
  List<Opcion> get opcionesEfectivas =>
      tipo == TipoPregunta.sino ? const [Opcion.si, Opcion.no] : opciones;

  Pregunta copyWith({
    String? enunciado,
    DateTime? cierre,
    Reglas? reglas,
    List<Opcion>? opciones,
    Valor? resultado,
    bool borrarResultado = false,
  }) =>
      Pregunta(
        id: id,
        tipo: tipo,
        enunciado: enunciado ?? this.enunciado,
        cierre: cierre ?? this.cierre,
        reglas: reglas ?? this.reglas,
        orden: orden,
        opciones: opciones ?? this.opciones,
        equipoLocal: equipoLocal,
        equipoVisitante: equipoVisitante,
        unidad: unidad,
        puestos: puestos,
        fuente: fuente,
        partidoId: partidoId,
        resultado: borrarResultado ? null : (resultado ?? this.resultado),
      );

  Map<String, dynamic> toMap() => {
        'tipo': tipo.name,
        'enunciado': enunciado,
        'orden': orden,
        'cierre': cierre,
        'reglas': reglas.toMap(),
        'opciones': [for (final o in opciones) o.toMap()],
        'equipoLocal': equipoLocal,
        'equipoVisitante': equipoVisitante,
        'unidad': unidad,
        'puestos': puestos,
        'fuente': fuente.name,
        'partidoId': partidoId,
        'resultado': resultado?.toMap(),
      };

  factory Pregunta.fromMap(String id, Map<String, dynamic> m) => Pregunta(
        id: id,
        tipo: TipoPregunta.values.byName(m['tipo'] as String),
        enunciado: m['enunciado'] as String,
        orden: (m['orden'] as num? ?? 0).toInt(),
        cierre: leerFecha(m['cierre']),
        reglas: Reglas.fromMap(Map<String, dynamic>.from(m['reglas'] as Map)),
        opciones: [
          for (final o in (m['opciones'] as List? ?? const []))
            Opcion.fromMap(Map<String, dynamic>.from(o as Map)),
        ],
        equipoLocal: m['equipoLocal'] as String?,
        equipoVisitante: m['equipoVisitante'] as String?,
        unidad: m['unidad'] as String?,
        puestos: (m['puestos'] as num?)?.toInt(),
        fuente: FuenteResultado.values.byName(m['fuente'] as String? ?? 'manual'),
        partidoId: m['partidoId'] as String?,
        resultado: m['resultado'] == null
            ? null
            : Valor.fromMap(Map<String, dynamic>.from(m['resultado'] as Map)),
      );
}
