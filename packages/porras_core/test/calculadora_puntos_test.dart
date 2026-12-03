import 'package:test/test.dart';
import 'package:porras_core/porras_core.dart';

final _cierre = DateTime(2026, 12, 1);

Apuesta _ap(String uid, Valor v) =>
    Apuesta(userId: uid, preguntaId: 'p', valor: v, fecha: _cierre);

void main() {
  group('Marcador (exacto 8, signo 3)', () {
    final p = Pregunta(
      id: 'p',
      tipo: TipoPregunta.marcador,
      enunciado: 'Granada - Betis',
      cierre: _cierre,
      reglas: const ReglasMarcador(exacto: 8, signo: 3),
      resultado: const ValorMarcador(local: 2, visitante: 1),
    );

    test('exacto, solo signo y fallo', () {
      final r = calcularPuntos(p, [
        _ap('ana', const ValorMarcador(local: 2, visitante: 1)),
        _ap('luis', const ValorMarcador(local: 1, visitante: 0)),
        _ap('paco', const ValorMarcador(local: 0, visitante: 0)),
      ]);
      expect(r, {'ana': 8, 'luis': 3, 'paco': 0});
    });

    test('acumulando, el exacto suma también el signo', () {
      final r = calcularPuntos(
        p.copyWith(reglas: const ReglasMarcador(exacto: 8, signo: 3, acumular: true)),
        [_ap('ana', const ValorMarcador(local: 2, visitante: 1))],
      );
      expect(r['ana'], 11);
    });
  });

  test('Opción: sexo del bebé, 10 puntos', () {
    final p = Pregunta(
      id: 'p',
      tipo: TipoPregunta.opcion,
      enunciado: '¿Niño o niña?',
      cierre: _cierre,
      opciones: const [Opcion('nino', 'Niño'), Opcion('nina', 'Niña')],
      reglas: const ReglasOpcion(acierto: 10),
      resultado: const ValorOpcion('nina'),
    );
    final r = calcularPuntos(p, [
      _ap('ana', const ValorOpcion('nina')),
      _ap('luis', const ValorOpcion('nino')),
      _ap('trampa', const ValorOpcion('perro')), // opción inexistente
    ]);
    expect(r, {'ana': 10, 'luis': 0, 'trampa': 0});
  });

  test('Número: peso con tramos y bonus al más cercano', () {
    final p = Pregunta(
      id: 'p',
      tipo: TipoPregunta.numero,
      enunciado: '¿Cuánto pesa?',
      cierre: _cierre,
      reglas: ReglasNumero(
        exacto: 15,
        tramos: const [Tramo(0.3, 3), Tramo(0.1, 8)], // se ordenan solos
        masCercano: 5,
      ),
      resultado: const ValorNumero(3.25),
    );
    final r = calcularPuntos(p, [
      _ap('ana', const ValorNumero(3.3)), // a 0,05 → 8 + 5 (más cercana)
      _ap('luis', const ValorNumero(3.0)), // a 0,25 → 3
      _ap('paco', const ValorNumero(4.0)), // a 0,75 → 0
    ]);
    expect(r, {'ana': 13, 'luis': 3, 'paco': 0});
  });

  test('Fecha: mismo día es exacto', () {
    final p = Pregunta(
      id: 'p',
      tipo: TipoPregunta.fecha,
      enunciado: '¿Qué día nace?',
      cierre: _cierre,
      reglas: ReglasFecha(exacto: 15, tramos: const [Tramo(1440, 8)]),
      resultado: ValorFecha(DateTime(2027, 3, 10, 4, 30)),
    );
    final r = calcularPuntos(p, [
      _ap('ana', ValorFecha(DateTime(2027, 3, 10, 22))),
      _ap('luis', ValorFecha(DateTime(2027, 3, 11, 1))),
      _ap('paco', ValorFecha(DateTime(2027, 3, 20))),
    ]);
    expect(r, {'ana': 15, 'luis': 8, 'paco': 0});
  });

  test('Ranking: podio', () {
    final p = Pregunta(
      id: 'p',
      tipo: TipoPregunta.ranking,
      enunciado: 'Podio de Eurovisión',
      cierre: _cierre,
      puestos: 3,
      opciones: const [
        Opcion('es', 'España'),
        Opcion('it', 'Italia'),
        Opcion('se', 'Suecia'),
        Opcion('fr', 'Francia'),
      ],
      reglas: const ReglasRanking(posicionExacta: 5, estaEnTop: 2, pleno: 10),
      resultado: const ValorRanking(['se', 'it', 'es']),
    );
    final r = calcularPuntos(p, [
      _ap('ana', const ValorRanking(['se', 'it', 'es'])), // 15 + 10 de pleno
      _ap('luis', const ValorRanking(['it', 'se', 'fr'])), // 2 + 2
    ]);
    expect(r, {'ana': 25, 'luis': 4});
  });

  test('Serialización ida y vuelta', () {
    final p = Pregunta(
      id: 'p',
      tipo: TipoPregunta.numero,
      enunciado: 'Peso',
      cierre: _cierre,
      reglas: ReglasNumero(exacto: 15, tramos: const [Tramo(0.1, 8)]),
      resultado: const ValorNumero(3.2),
    );
    final copia = Pregunta.fromMap('p', p.toMap());
    expect(copia.resultado, const ValorNumero(3.2));
    expect((copia.reglas as ReglasNumero).tramos.single.puntos, 8);
  });
}
