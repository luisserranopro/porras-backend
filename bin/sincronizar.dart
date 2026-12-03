// Sincroniza los partidos de football-data.org con Firestore y resuelve las
// preguntas de las porras enlazadas a partidos que ya han terminado.
//
// Lo ejecuta GitHub Actions cada 15 minutos (.github/workflows/sincronizar.yml).
// También se puede lanzar a mano:
//
//   FOOTBALL_DATA_TOKEN=... FIREBASE_SERVICE_ACCOUNT="$(cat clave.json)" dart run bin/sincronizar.dart
//
// Variables de entorno:
//   FOOTBALL_DATA_TOKEN       clave de football-data.org
//   FIREBASE_SERVICE_ACCOUNT  contenido JSON de la clave de la cuenta de servicio
//   COMPETICIONES             códigos separados por comas (por defecto PD,CL)
//
// Importante: los registros de GitHub Actions de un repo público los puede ver
// cualquiera. Este script solo escribe recuentos, nunca datos de las porras.

import 'dart:io';

import 'package:porras_backend/firestore_rest.dart';
import 'package:porras_backend/football_data.dart';
import 'package:porras_core/porras_core.dart';

/// Días hacia atrás y hacia delante que se sincronizan.
const diasAtras = 3;
const diasDelante = 21;

Future<void> main() async {
  final env = Platform.environment;
  final token = env['FOOTBALL_DATA_TOKEN'] ?? '';
  final cuenta = env['FIREBASE_SERVICE_ACCOUNT'] ?? '';
  if (token.isEmpty || cuenta.isEmpty) {
    // Sin secretos todavía: no es un error (así no llegan avisos de fallo).
    print('::warning::Faltan los secretos FOOTBALL_DATA_TOKEN o FIREBASE_SERVICE_ACCOUNT. '
        'Añádelos en Settings → Secrets and variables → Actions.');
    return;
  }
  final competiciones = (env['COMPETICIONES'] ?? 'PD,CL')
      .split(',')
      .map((c) => c.trim().toUpperCase())
      .where((c) => c.isNotEmpty)
      .toList();

  final api = FootballData(token);
  final db = await Firestore.conCuentaDeServicio(cuenta);
  try {
    // 1. Partidos de la API
    final ahora = DateTime.now().toUtc();
    final partidos = <Partido>[];
    for (var i = 0; i < competiciones.length; i++) {
      // Plan gratuito: 10 peticiones por minuto
      if (i > 0) await Future<void>.delayed(const Duration(seconds: 7));
      final lista = await api.partidos(competiciones[i],
          ahora.subtract(const Duration(days: diasAtras)), ahora.add(const Duration(days: diasDelante)));
      partidos.addAll(lista);
      print('${competiciones[i]}: ${lista.length} partidos');
    }

    // 2. Guardar los que han cambiado
    final guardados = await db.leerVarios([for (final p in partidos) 'partidos/${p.id}']);
    final escrituras = <Escritura>[];
    final aplazados = <Partido>[];
    for (final p in partidos) {
      final antes = guardados['partidos/${p.id}'];
      final nuevo = p.toMap();
      if (antes == null || nuevo.entries.any((e) => antes[e.key] != e.value)) {
        escrituras.add(Actualizar('partidos/${p.id}', nuevo));
      }
      if (antes != null && antes['inicio'] != null && antes['inicio'] != p.inicio) {
        aplazados.add(p);
      }
    }
    await db.confirmar(escrituras);
    print('Partidos actualizados: ${escrituras.length}');

    // 3. Si un partido cambia de hora, las preguntas abiertas cierran a la nueva hora
    var movidas = 0;
    for (final p in aplazados) {
      movidas += await _moverCierre(db, p);
    }
    if (movidas > 0) print('Preguntas con nueva hora de cierre: $movidas');

    // 4. Resolver las preguntas de los partidos terminados
    var resueltas = 0;
    for (final p in partidos) {
      if (p.resultado == null) continue;
      if (guardados['partidos/${p.id}']?['procesado'] == true) continue;
      resueltas += await _resolver(db, p);
      await db.confirmar([Actualizar('partidos/${p.id}', {'procesado': true})]);
    }
    print('Preguntas resueltas: $resueltas');
  } finally {
    api.cerrar();
    db.cerrar();
  }
}

/// Preguntas (de cualquier porra) enlazadas a un partido: ruta -> pregunta.
Future<Map<String, Pregunta>> _preguntasDe(Firestore db, Partido p) async {
  final docs = await db.buscarEnGrupo('preguntas', 'partidoId', p.id);
  final preguntas = <String, Pregunta>{};
  docs.forEach((ruta, datos) {
    try {
      preguntas[ruta] = Pregunta.fromMap(ruta.split('/').last, datos);
    } catch (e) {
      stderr.writeln('Pregunta con datos no válidos, se ignora ($e)');
    }
  });
  return preguntas;
}

Future<int> _moverCierre(Firestore db, Partido p) async {
  final escrituras = <Escritura>[
    for (final e in (await _preguntasDe(db, p)).entries)
      if (!e.value.resuelta) Actualizar(e.key, {'cierre': p.inicio}),
  ];
  await db.confirmar(escrituras);
  return escrituras.length;
}

Future<int> _resolver(Firestore db, Partido p) async {
  var n = 0;
  for (final MapEntry(key: ruta, value: pregunta) in (await _preguntasDe(db, p)).entries) {
    // Si el admin ya puso el resultado a mano, manda el admin.
    if (pregunta.resuelta || pregunta.tipo != TipoPregunta.marcador) continue;

    final resuelta = pregunta.copyWith(resultado: p.resultado);
    final apuestas = <Apuesta>[];
    (await db.listar('$ruta/apuestas')).forEach((rutaApuesta, datos) {
      try {
        apuestas.add(Apuesta.fromMap(rutaApuesta.split('/').last, datos));
      } catch (_) {
        // apuesta mal formada: no puntúa
      }
    });
    final r = calcularResolucion(resuelta, apuestas);

    // ruta = porras/{porraId}/preguntas/{preguntaId}
    final rutaPorra = ruta.split('/').take(2).join('/');
    await db.confirmar([
      Actualizar(ruta, {'resultado': p.resultado!.toMap()}),
      for (final e in r.puntos.entries) Actualizar('$ruta/apuestas/${e.key}', {'puntos': e.value}),
      if (r.incrementos.isNotEmpty)
        Incrementar(rutaPorra, {for (final e in r.incrementos.entries) 'puntos.${e.key}': e.value}),
    ]);
    n++;
  }
  return n;
}
