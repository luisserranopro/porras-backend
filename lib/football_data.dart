// Cliente de football-data.org (API v4).
//
// Plan gratuito: 12 competiciones y 10 peticiones por minuto. Obliga a mostrar
// la atribución «Datos de fútbol: football-data.org» en la app.

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:porras_core/porras_core.dart';

class FootballData {
  final String token;
  final http.Client _http;

  FootballData(this.token, [http.Client? cliente]) : _http = cliente ?? http.Client();

  void cerrar() => _http.close();

  /// Partidos de una competición (código: PD = LaLiga, CL = Champions…)
  /// entre dos fechas, ambas incluidas.
  Future<List<Partido>> partidos(String competicion, DateTime desde, DateTime hasta) async {
    String dia(DateTime d) => d.toUtc().toIso8601String().substring(0, 10);
    final uri = Uri.https('api.football-data.org', '/v4/competitions/$competicion/matches', {
      'dateFrom': dia(desde),
      'dateTo': dia(hasta),
    });
    final r = await _http.get(uri, headers: {'X-Auth-Token': token});
    if (r.statusCode == 429) {
      throw Exception('football-data: demasiadas peticiones (máx. 10 por minuto)');
    }
    if (r.statusCode != 200) {
      throw Exception('football-data $competicion: ${r.statusCode} ${r.body}');
    }
    final datos = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    final comp = datos['competition'] as Map<String, dynamic>?;
    return [
      for (final m in (datos['matches'] as List? ?? const []))
        Partido.deFootballData(
          {...(m as Map<String, dynamic>), if (m['competition'] == null && comp != null) 'competition': comp},
          competicion: competicion,
        ),
    ];
  }
}
