/// Reglas de puntuación de una pregunta. Las fija el ADMINISTRADOR al crear
/// la porra. Poner un valor a 0 desactiva ese tipo de acierto.
sealed class Reglas {
  const Reglas();

  String get tipo;
  Map<String, dynamic> toMap();

  static Reglas fromMap(Map<String, dynamic> m) => switch (m['tipo']) {
        'marcador' => ReglasMarcador(
            exacto: _int(m['exacto']),
            signo: _int(m['signo']),
            diferencia: _int(m['diferencia']),
            golesEquipo: _int(m['golesEquipo']),
            acumular: m['acumular'] as bool? ?? false,
          ),
        'opcion' => ReglasOpcion(
            acierto: _int(m['acierto']),
            porOpcion: (m['porOpcion'] as Map? ?? const {})
                .map((k, v) => MapEntry(k as String, _int(v))),
          ),
        'numero' => ReglasNumero(
            exacto: _int(m['exacto']),
            tramos: _tramos(m['tramos']),
            masCercano: _int(m['masCercano']),
          ),
        'fecha' => ReglasFecha(
            exacto: _int(m['exacto']),
            precision: PrecisionFecha.values.byName(m['precision'] as String),
            tramos: _tramos(m['tramos']),
            masCercano: _int(m['masCercano']),
          ),
        'ranking' => ReglasRanking(
            posicionExacta: _int(m['posicionExacta']),
            estaEnTop: _int(m['estaEnTop']),
            pleno: _int(m['pleno']),
          ),
        _ => throw FormatException('Tipo de reglas desconocido: ${m['tipo']}'),
      };
}

/// Partidos. Ejemplo: exacto 8, signo 3.
///
/// - Si aciertas el resultado exacto ganas [exacto]. Con [acumular] a true
///   se suman además el resto de aciertos (signo, diferencia, goles).
/// - Si no es exacto: [signo] por acertar 1X2, [diferencia] por acertar
///   además la diferencia de goles, y [golesEquipo] por cada equipo
///   cuyos goles aciertes.
final class ReglasMarcador extends Reglas {
  final int exacto;
  final int signo;
  final int diferencia;
  final int golesEquipo;
  final bool acumular;

  const ReglasMarcador({
    this.exacto = 8,
    this.signo = 3,
    this.diferencia = 0,
    this.golesEquipo = 0,
    this.acumular = false,
  });

  @override
  String get tipo => 'marcador';

  @override
  Map<String, dynamic> toMap() => {
        'tipo': tipo,
        'exacto': exacto,
        'signo': signo,
        'diferencia': diferencia,
        'golesEquipo': golesEquipo,
        'acumular': acumular,
      };
}

/// Opción única y sí/no. Ejemplo: sexo del bebé, 10 puntos.
///
/// [porOpcion] permite dar puntos distintos según la opción acertada
/// (p. ej. acertar que gana el favorito 2 y la sorpresa 6). Si una opción
/// no aparece en el mapa, vale [acierto].
final class ReglasOpcion extends Reglas {
  final int acierto;
  final Map<String, int> porOpcion;

  const ReglasOpcion({this.acierto = 5, this.porOpcion = const {}});

  int puntosDe(String opcionId) => porOpcion[opcionId] ?? acierto;

  @override
  String get tipo => 'opcion';

  @override
  Map<String, dynamic> toMap() =>
      {'tipo': tipo, 'acierto': acierto, 'porOpcion': porOpcion};
}

/// Un tramo de aproximación: si te quedas a [margen] o menos del valor real,
/// ganas [puntos]. Se aplica el primer tramo (el más estrecho) que cumplas.
class Tramo {
  /// En las unidades de la pregunta (kg, goles…). En fechas, en MINUTOS.
  final double margen;
  final int puntos;

  const Tramo(this.margen, this.puntos) : assert(margen >= 0);

  Map<String, dynamic> toMap() => {'margen': margen, 'puntos': puntos};

  factory Tramo.fromMap(Map<String, dynamic> m) =>
      Tramo((m['margen'] as num).toDouble(), _int(m['puntos']));
}

/// Números. Ejemplo: peso del bebé en kg.
/// exacto 10, tramos [±0,1 → 5, ±0,3 → 2], masCercano 3.
///
/// [masCercano] es un bonus para quien más se acerque (si empatan,
/// para todos), se sume o no a lo anterior.
final class ReglasNumero extends Reglas {
  final int exacto;
  final List<Tramo> tramos;
  final int masCercano;

  ReglasNumero({
    this.exacto = 10,
    List<Tramo> tramos = const [],
    this.masCercano = 0,
  }) : tramos = _ordenar(tramos);

  @override
  String get tipo => 'numero';

  @override
  Map<String, dynamic> toMap() => {
        'tipo': tipo,
        'exacto': exacto,
        'tramos': [for (final t in tramos) t.toMap()],
        'masCercano': masCercano,
      };
}

/// Qué se considera "acertar exacto" una fecha.
enum PrecisionFecha { dia, hora, minuto }

/// Fechas. Ejemplo: día del parto.
/// exacto 10 (mismo día), tramos [±1 día → 5, ±3 días → 2].
/// Los márgenes de los tramos van en minutos (1 día = 1440).
final class ReglasFecha extends Reglas {
  final int exacto;
  final PrecisionFecha precision;
  final List<Tramo> tramos;
  final int masCercano;

  ReglasFecha({
    this.exacto = 10,
    this.precision = PrecisionFecha.dia,
    List<Tramo> tramos = const [],
    this.masCercano = 0,
  }) : tramos = _ordenar(tramos);

  @override
  String get tipo => 'fecha';

  @override
  Map<String, dynamic> toMap() => {
        'tipo': tipo,
        'exacto': exacto,
        'precision': precision.name,
        'tramos': [for (final t in tramos) t.toMap()],
        'masCercano': masCercano,
      };
}

/// Rankings. Ejemplo: podio de Eurovisión.
/// - [posicionExacta] por cada elemento en su puesto exacto.
/// - [estaEnTop] por cada elemento que está en el top pero en otro puesto.
/// - [pleno] de bonus si aciertas el orden completo.
final class ReglasRanking extends Reglas {
  final int posicionExacta;
  final int estaEnTop;
  final int pleno;

  const ReglasRanking({
    this.posicionExacta = 5,
    this.estaEnTop = 2,
    this.pleno = 10,
  });

  @override
  String get tipo => 'ranking';

  @override
  Map<String, dynamic> toMap() => {
        'tipo': tipo,
        'posicionExacta': posicionExacta,
        'estaEnTop': estaEnTop,
        'pleno': pleno,
      };
}

int _int(dynamic v) => (v as num? ?? 0).toInt();

List<Tramo> _tramos(dynamic v) => [
      for (final t in (v as List? ?? const []))
        Tramo.fromMap(Map<String, dynamic>.from(t as Map)),
    ];

List<Tramo> _ordenar(List<Tramo> t) =>
    List.unmodifiable([...t]..sort((a, b) => a.margen.compareTo(b.margen)));
