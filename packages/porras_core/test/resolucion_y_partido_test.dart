import 'package:porras_core/porras_core.dart';
import 'package:test/test.dart';

void main() {
  test('Corregir un resultado solo suma la diferencia', () {
    final p = Plantillas.partido(
      id: 'p',
      local: 'Granada',
      visitante: 'Betis',
      inicio: DateTime(2026, 12, 1),
    ).copyWith(resultado: const ValorMarcador(local: 1, visitante: 1));

    // Ana ya tenía 8 puntos (el admin había puesto 2-1 por error).
    final apuestas = [
      Apuesta(
        userId: 'ana',
        preguntaId: 'p',
        valor: const ValorMarcador(local: 2, visitante: 1),
        fecha: DateTime(2026, 11, 30),
        puntos: 8,
      ),
      Apuesta(
        userId: 'luis',
        preguntaId: 'p',
        valor: const ValorMarcador(local: 0, visitante: 0),
        fecha: DateTime(2026, 11, 30),
        puntos: 0,
      ),
    ];
    final r = calcularResolucion(p, apuestas);
    expect(r.puntos, {'ana': 0, 'luis': 3});
    expect(r.incrementos, {'ana': -8, 'luis': 3});
  });

  test('Partido desde football-data: cuentan los 90 minutos', () {
    final p = Partido.deFootballData({
      'id': 12345,
      'utcDate': '2026-12-06T20:00:00Z',
      'status': 'FINISHED',
      'matchday': 15,
      'competition': {'code': 'CL', 'name': 'UEFA Champions League'},
      'homeTeam': {'name': 'Real Madrid CF', 'shortName': 'Real Madrid', 'crest': 'x.png'},
      'awayTeam': {'name': 'FC Bayern München', 'shortName': 'Bayern'},
      'score': {
        'duration': 'PENALTY_SHOOTOUT',
        'fullTime': {'home': 6, 'away': 5},
        'regularTime': {'home': 1, 'away': 1},
      },
    });
    expect(p.id, '12345');
    expect(p.titulo, 'Real Madrid - Bayern');
    expect(p.estado, EstadoPartido.terminado);
    expect(p.resultado, const ValorMarcador(local: 1, visitante: 1));
    expect(Partido.fromMap(p.id, p.toMap()).inicio, p.inicio);
  });
}
