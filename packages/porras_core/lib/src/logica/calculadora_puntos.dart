import '../models/apuesta.dart';
import '../models/pregunta.dart';
import '../models/reglas.dart';
import '../models/valor.dart';

/// Calcula los puntos de todas las apuestas de una pregunta ya resuelta.
///
/// Recibe TODAS las apuestas porque algunas reglas (el bonus "más cercano")
/// dependen de lo que hayan apostado los demás.
///
/// Devuelve uid -> puntos. Las apuestas con un valor que no encaja con
/// la pregunta reciben 0.
Map<String, int> calcularPuntos(Pregunta pregunta, List<Apuesta> apuestas) {
  final resultado = pregunta.resultado;
  if (resultado == null) {
    throw StateError('La pregunta ${pregunta.id} aún no tiene resultado');
  }

  final validas = [
    for (final a in apuestas)
      if (pregunta.valorValido(a.valor)) a,
  ];
  final puntos = {for (final a in apuestas) a.userId: 0};

  switch ((pregunta.reglas, resultado)) {
    case (ReglasMarcador r, ValorMarcador real):
      for (final a in validas) {
        puntos[a.userId] = _marcador(r, a.valor as ValorMarcador, real);
      }

    case (ReglasOpcion r, ValorOpcion real):
      for (final a in validas) {
        final acierto = (a.valor as ValorOpcion).opcionId == real.opcionId;
        puntos[a.userId] = acierto ? r.puntosDe(real.opcionId) : 0;
      }

    case (ReglasNumero r, ValorNumero real):
      final distancias = {
        for (final a in validas)
          a.userId: ((a.valor as ValorNumero).numero - real.numero).abs(),
      };
      _porDistancia(puntos, distancias, r.exacto, r.tramos, r.masCercano,
          esExacto: (d) => d < 1e-9);

    case (ReglasFecha r, ValorFecha real):
      final distancias = {
        for (final a in validas)
          a.userId: (a.valor as ValorFecha)
              .fecha
              .difference(real.fecha)
              .inMinutes
              .abs()
              .toDouble(),
      };
      final exactos = {
        for (final a in validas)
          if (_mismaFecha((a.valor as ValorFecha).fecha, real.fecha, r.precision))
            a.userId,
      };
      _porDistancia(puntos, distancias, r.exacto, r.tramos, r.masCercano,
          esExactoUid: exactos.contains);

    case (ReglasRanking r, ValorRanking real):
      for (final a in validas) {
        puntos[a.userId] = _ranking(r, a.valor as ValorRanking, real);
      }

    default:
      throw StateError('Reglas y resultado no coinciden en ${pregunta.id}');
  }
  return puntos;
}

/// Lo que hay que escribir en Firestore al resolver (o corregir) una pregunta.
class Resolucion {
  /// uid -> puntos nuevos de su apuesta.
  final Map<String, int> puntos;

  /// uid -> cuánto cambia su total en la porra (puntos nuevos − anteriores).
  /// Así, si el admin corrige un resultado, la clasificación se ajusta sola.
  final Map<String, int> incrementos;

  const Resolucion(this.puntos, this.incrementos);
}

/// Calcula los puntos y los incrementos de la clasificación. La usan igual
/// la app (resultado manual) y el script de sincronización (resultado de la API).
Resolucion calcularResolucion(Pregunta pregunta, List<Apuesta> apuestas) {
  final puntos = calcularPuntos(pregunta, apuestas);
  final incrementos = <String, int>{};
  for (final a in apuestas) {
    final d = puntos[a.userId]! - (a.puntos ?? 0);
    if (d != 0) incrementos[a.userId] = d;
  }
  return Resolucion(puntos, incrementos);
}

/// Suma los puntos de todas las apuestas puntuadas: uid -> total.
Map<String, int> totales(Iterable<Apuesta> apuestas) {
  final t = <String, int>{};
  for (final a in apuestas) {
    t[a.userId] = (t[a.userId] ?? 0) + (a.puntos ?? 0);
  }
  return t;
}

int _marcador(ReglasMarcador r, ValorMarcador a, ValorMarcador real) {
  final exacto = a == real;
  if (exacto && !r.acumular) return r.exacto;

  final signoOk = a.signo == real.signo;
  var p = exacto ? r.exacto : 0;
  if (signoOk) p += r.signo;
  if (signoOk && a.diferencia == real.diferencia) p += r.diferencia;
  if (a.local == real.local) p += r.golesEquipo;
  if (a.visitante == real.visitante) p += r.golesEquipo;
  return p;
}

int _ranking(ReglasRanking r, ValorRanking a, ValorRanking real) {
  var p = 0;
  var todosExactos = true;
  for (var i = 0; i < a.orden.length; i++) {
    if (i < real.orden.length && a.orden[i] == real.orden[i]) {
      p += r.posicionExacta;
    } else {
      todosExactos = false;
      if (real.orden.contains(a.orden[i])) p += r.estaEnTop;
    }
  }
  if (todosExactos && a.orden.length == real.orden.length) p += r.pleno;
  return p;
}

/// Lógica común a números y fechas: exacto, si no el primer tramo que
/// se cumpla, y después el bonus para el más cercano.
void _porDistancia(
  Map<String, int> puntos,
  Map<String, double> distancias,
  int exacto,
  List<Tramo> tramos,
  int masCercano, {
  bool Function(double distancia)? esExacto,
  bool Function(String uid)? esExactoUid,
}) {
  distancias.forEach((uid, d) {
    final acierto = esExactoUid?.call(uid) ?? esExacto!(d);
    if (acierto) {
      puntos[uid] = exacto;
    } else {
      final tramo = tramos.where((t) => d <= t.margen).firstOrNull;
      puntos[uid] = tramo?.puntos ?? 0;
    }
  });

  if (masCercano > 0 && distancias.isNotEmpty) {
    final minima = distancias.values.reduce((a, b) => a < b ? a : b);
    distancias.forEach((uid, d) {
      if (d == minima) puntos[uid] = puntos[uid]! + masCercano;
    });
  }
}

bool _mismaFecha(DateTime a, DateTime b, PrecisionFecha p) {
  a = a.toLocal();
  b = b.toLocal();
  final mismoDia = a.year == b.year && a.month == b.month && a.day == b.day;
  return switch (p) {
    PrecisionFecha.dia => mismoDia,
    PrecisionFecha.hora => mismoDia && a.hour == b.hour,
    PrecisionFecha.minuto => mismoDia && a.hour == b.hour && a.minute == b.minute,
  };
}
