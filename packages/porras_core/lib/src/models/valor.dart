/// Valor de una respuesta. Se usa tanto para la APUESTA de un jugador
/// como para el RESULTADO real que fija el administrador (o la API).
///
/// Es una clase sellada: cada tipo de pregunta tiene su propio valor
/// y el compilador obliga a tratarlos todos en los `switch`.
sealed class Valor {
  const Valor();

  /// Discriminador que se guarda en Firestore para saber qué subclase es.
  String get tipo;

  Map<String, dynamic> toMap();

  static Valor fromMap(Map<String, dynamic> m) => switch (m['tipo']) {
        'marcador' => ValorMarcador(
            local: (m['local'] as num).toInt(),
            visitante: (m['visitante'] as num).toInt(),
          ),
        'opcion' => ValorOpcion(m['opcionId'] as String),
        'numero' => ValorNumero((m['numero'] as num).toDouble()),
        'fecha' => ValorFecha(leerFecha(m['fecha'])),
        'ranking' => ValorRanking(List<String>.from(m['orden'] as List)),
        _ => throw FormatException('Tipo de valor desconocido: ${m['tipo']}'),
      };
}

/// Signo de un partido: gana el local, empate o gana el visitante (1X2).
enum Signo { local, empate, visitante }

final class ValorMarcador extends Valor {
  final int local;
  final int visitante;

  const ValorMarcador({required this.local, required this.visitante})
      : assert(local >= 0 && visitante >= 0);

  Signo get signo => local > visitante
      ? Signo.local
      : local < visitante
          ? Signo.visitante
          : Signo.empate;

  int get diferencia => local - visitante;

  @override
  String get tipo => 'marcador';

  @override
  Map<String, dynamic> toMap() =>
      {'tipo': tipo, 'local': local, 'visitante': visitante};

  @override
  bool operator ==(Object o) =>
      o is ValorMarcador && o.local == local && o.visitante == visitante;

  @override
  int get hashCode => Object.hash(local, visitante);

  @override
  String toString() => '$local-$visitante';
}

/// Sirve para preguntas de opción única y de sí/no.
final class ValorOpcion extends Valor {
  final String opcionId;
  const ValorOpcion(this.opcionId);

  @override
  String get tipo => 'opcion';

  @override
  Map<String, dynamic> toMap() => {'tipo': tipo, 'opcionId': opcionId};

  @override
  bool operator ==(Object o) => o is ValorOpcion && o.opcionId == opcionId;

  @override
  int get hashCode => opcionId.hashCode;
}

final class ValorNumero extends Valor {
  final double numero;
  const ValorNumero(this.numero);

  @override
  String get tipo => 'numero';

  @override
  Map<String, dynamic> toMap() => {'tipo': tipo, 'numero': numero};

  @override
  bool operator ==(Object o) => o is ValorNumero && o.numero == numero;

  @override
  int get hashCode => numero.hashCode;
}

final class ValorFecha extends Valor {
  final DateTime fecha;
  const ValorFecha(this.fecha);

  @override
  String get tipo => 'fecha';

  // El SDK de Firestore convierte DateTime en Timestamp al guardar.
  @override
  Map<String, dynamic> toMap() => {'tipo': tipo, 'fecha': fecha};

  @override
  bool operator ==(Object o) => o is ValorFecha && o.fecha == fecha;

  @override
  int get hashCode => fecha.hashCode;
}

/// Orden de elementos (ids de opción): el primero es la posición 1.
final class ValorRanking extends Valor {
  final List<String> orden;
  const ValorRanking(this.orden);

  @override
  String get tipo => 'ranking';

  @override
  Map<String, dynamic> toMap() => {'tipo': tipo, 'orden': orden};

  @override
  bool operator ==(Object o) {
    if (o is! ValorRanking || o.orden.length != orden.length) return false;
    for (var i = 0; i < orden.length; i++) {
      if (o.orden[i] != orden[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(orden);
}

/// Firestore devuelve Timestamp al leer; aquí aceptamos también DateTime
/// o milisegundos para que los modelos no dependan de cloud_firestore.
DateTime leerFecha(dynamic v) {
  if (v is DateTime) return v;
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  if (v is String) return DateTime.parse(v);
  return (v as dynamic).toDate() as DateTime; // Timestamp
}
