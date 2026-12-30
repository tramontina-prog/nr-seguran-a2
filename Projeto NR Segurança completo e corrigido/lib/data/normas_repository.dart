import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/norma.dart';

/// Carrega o catálogo das 38 NRs embutido no app (`assets/nrs.json`).
class NormasRepository {
  List<Norma>? _cache;

  Future<List<Norma>> carregar() async {
    if (_cache != null) return _cache!;
    final texto = await rootBundle.loadString('assets/nrs.json');
    final dados = jsonDecode(texto) as Map<String, dynamic>;
    final lista = (dados['normas'] as List)
        .map((item) => Norma.fromJson(item as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    _cache = lista;
    return lista;
  }

  Norma? porNumero(List<Norma> normas, int numero) {
    for (final norma in normas) {
      if (norma.id == numero) return norma;
    }
    return null;
  }
}
