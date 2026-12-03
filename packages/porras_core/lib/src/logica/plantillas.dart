import '../models/pregunta.dart';
import '../models/reglas.dart';

/// Plantillas para crear porras con un toque. El administrador puede
/// cambiar después cualquier enunciado, opción o puntuación.
abstract final class Plantillas {
  static List<Pregunta> bebe({required DateTime cierre}) => [
        Pregunta(
          id: 'sexo',
          orden: 0,
          tipo: TipoPregunta.opcion,
          enunciado: '¿Niño o niña?',
          cierre: cierre,
          opciones: const [Opcion('nino', 'Niño'), Opcion('nina', 'Niña')],
          reglas: const ReglasOpcion(acierto: 10),
        ),
        Pregunta(
          id: 'dia',
          orden: 1,
          tipo: TipoPregunta.fecha,
          enunciado: '¿Qué día nace?',
          cierre: cierre,
          reglas: ReglasFecha(
            exacto: 15,
            precision: PrecisionFecha.dia,
            tramos: const [Tramo(1440, 8), Tramo(4320, 3)], // ±1 y ±3 días
            masCercano: 5,
          ),
        ),
        Pregunta(
          id: 'peso',
          orden: 2,
          tipo: TipoPregunta.numero,
          enunciado: '¿Cuánto pesa?',
          unidad: 'kg',
          cierre: cierre,
          reglas: ReglasNumero(
            exacto: 15,
            tramos: const [Tramo(0.1, 8), Tramo(0.3, 3)],
            masCercano: 5,
          ),
        ),
        Pregunta(
          id: 'nombre',
          orden: 3,
          tipo: TipoPregunta.sino,
          enunciado: '¿Le ponen el nombre de algún abuelo o abuela?',
          cierre: cierre,
          reglas: const ReglasOpcion(acierto: 5),
        ),
      ];

  static Pregunta partido({
    required String id,
    required String local,
    required String visitante,
    required DateTime inicio,
    String? partidoIdApi,
  }) =>
      Pregunta(
        id: id,
        tipo: TipoPregunta.marcador,
        enunciado: '$local - $visitante',
        equipoLocal: local,
        equipoVisitante: visitante,
        cierre: inicio,
        reglas: const ReglasMarcador(exacto: 8, signo: 3),
        fuente: partidoIdApi == null
            ? FuenteResultado.manual
            : FuenteResultado.api,
        partidoId: partidoIdApi,
      );
}
