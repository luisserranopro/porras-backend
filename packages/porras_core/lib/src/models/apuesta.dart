import 'valor.dart';

/// Documento: porras/{porraId}/preguntas/{preguntaId}/apuestas/{userId}
///
/// Usar el userId como id del documento garantiza una sola apuesta
/// por jugador y pregunta, y facilita las reglas de seguridad.
class Apuesta {
  final String userId;
  final String preguntaId;
  final Valor valor;
  final DateTime fecha;

  /// Null hasta que se resuelve la pregunta.
  final int? puntos;

  const Apuesta({
    required this.userId,
    required this.preguntaId,
    required this.valor,
    required this.fecha,
    this.puntos,
  });

  Apuesta conPuntos(int p) => Apuesta(
        userId: userId,
        preguntaId: preguntaId,
        valor: valor,
        fecha: fecha,
        puntos: p,
      );

  Map<String, dynamic> toMap() => {
        'preguntaId': preguntaId,
        'valor': valor.toMap(),
        'fecha': fecha,
        'puntos': puntos,
      };

  factory Apuesta.fromMap(String userId, Map<String, dynamic> m) => Apuesta(
        userId: userId,
        preguntaId: m['preguntaId'] as String,
        valor: Valor.fromMap(Map<String, dynamic>.from(m['valor'] as Map)),
        fecha: leerFecha(m['fecha']),
        puntos: (m['puntos'] as num?)?.toInt(),
      );
}
