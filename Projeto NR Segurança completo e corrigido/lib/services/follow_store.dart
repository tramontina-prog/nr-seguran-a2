import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/norma.dart';

/// Guarda quais NRs o usuário segue (para receber notificações).
///
/// A lista fica salva no aparelho (SharedPreferences) e sobrevive ao
/// fechamento do app.
class FollowStore extends ChangeNotifier {
  FollowStore(this._prefs) {
    final salvas = _prefs.getStringList(Config.chaveSeguidas) ?? const [];
    _seguidas = salvas.map(int.parse).toSet();
  }

  final SharedPreferences _prefs;
  Set<int> _seguidas = {};

  Set<int> get seguidas => Set.unmodifiable(_seguidas);
  int get quantidade => _seguidas.length;

  bool estaSeguindo(Norma norma) => _seguidas.contains(norma.id);

  Future<void> alternar(Norma norma) async {
    if (_seguidas.contains(norma.id)) {
      _seguidas.remove(norma.id);
    } else {
      _seguidas.add(norma.id);
    }
    await _salvar();
    notifyListeners();
  }

  /// Passa a seguir todas as NRs vigentes (as revogadas não mudam mais,
  /// mas podem ser seguidas individualmente na tela de detalhe).
  Future<void> seguirTodas(List<Norma> normas) async {
    _seguidas = normas.where((n) => n.vigente).map((n) => n.id).toSet();
    await _salvar();
    notifyListeners();
  }

  Future<void> deixarDeSeguirTodas() async {
    _seguidas = {};
    await _salvar();
    notifyListeners();
  }

  Future<void> _salvar() async {
    final lista = _seguidas.toList()..sort();
    await _prefs.setStringList(
      Config.chaveSeguidas,
      lista.map((id) => id.toString()).toList(),
    );
  }
}
