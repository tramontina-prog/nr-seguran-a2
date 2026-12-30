import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/norma.dart';
import 'follow_store.dart';
import 'notification_service.dart';

/// Verifica se alguma Norma Regulamentadora mudou na página oficial.
///
/// Como funciona:
/// 1. Baixa o feed JSON de [Config.feedUrl] (gerado pelo monitor em
///    `server/monitor_nrs.py`).
/// 2. Compara o `hash` de cada NR com o hash salvo no aparelho
///    (SharedPreferences, chave [Config.chaveHashes], guardado como uma
///    String JSON de `Map<String, String>` id -> hash).
/// 3. Na **primeira** verificação só grava a base, sem notificar nada
///    (senão o usuário receberia uma enxurrada de notificações).
/// 4. Nas seguintes, se uma NR **seguida** mudou, dispara uma notificação
///    local via [NotificationService.notificarAtualizacao].
///
/// O estado ([verificando], [ultimaVerificacao], [ultimaMensagem]) é
/// exposto para a UI via [ChangeNotifier] e sobrevive ao fechamento do app.
class UpdateService extends ChangeNotifier {
  UpdateService({
    required SharedPreferences prefs,
    required NotificationService notifications,
    required FollowStore followStore,
    required List<Norma> normas,
  })  : _prefs = prefs,
        _notifications = notifications,
        _followStore = followStore,
        _normas = normas {
    final salva = _prefs.getString(Config.chaveUltimaVerificacao);
    _ultimaVerificacao = salva == null ? null : DateTime.tryParse(salva);
    _ultimaMensagem = _prefs.getString(Config.chaveUltimaMensagem);
  }

  final SharedPreferences _prefs;
  final NotificationService _notifications;
  final FollowStore _followStore;
  final List<Norma> _normas;

  bool _verificando = false;
  bool _descartado = false;
  Timer? _timer;
  DateTime? _ultimaVerificacao;
  String? _ultimaMensagem;

  /// `true` enquanto uma verificação está em andamento.
  bool get verificando => _verificando;

  /// Quando foi a última verificação **bem-sucedida** (ou `null` se nunca).
  DateTime? get ultimaVerificacao => _ultimaVerificacao;

  /// Resultado da última tentativa, em linguagem simples, para a UI mostrar.
  String? get ultimaMensagem => _ultimaMensagem;

  /// Verifica o feed agora. Chamadas repetidas enquanto já está
  /// verificando são ignoradas.
  Future<void> verificarAgora() async {
    if (_verificando || _descartado) return;

    if (!Config.feedConfigurado) {
      await _registrarMensagem(
        'O feed de atualizações ainda não foi configurado. Defina a URL '
        'real em lib/config.dart (Config.feedUrl) para ativar a '
        'verificação de mudanças nas NRs.',
      );
      return;
    }

    _verificando = true;
    _avisar();
    try {
      final resposta = await http.get(
        Uri.parse(Config.feedUrl),
        headers: const {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 20));

      if (resposta.statusCode != 200) {
        await _registrarMensagem(
          'Não foi possível verificar: o servidor do feed respondeu com '
          'erro HTTP ${resposta.statusCode}. Tente novamente mais tarde.',
        );
        return;
      }

      final itens = _decodificarFeed(resposta.bodyBytes);
      await _compararENotificar(itens);
    } on TimeoutException {
      await _registrarMensagem(
        'A verificação demorou demais e foi interrompida. Verifique sua '
        'conexão com a internet e tente novamente.',
      );
    } on SocketException {
      await _registrarMensagem(
        'Sem conexão com a internet. Conecte-se e tente verificar de novo.',
      );
    } on http.ClientException {
      await _registrarMensagem(
        'Não foi possível conectar ao feed de atualizações. Verifique sua '
        'conexão com a internet e tente novamente.',
      );
    } on FormatException {
      await _registrarMensagem(
        'O feed retornou um conteúdo inválido (não é o JSON esperado). '
        'Avise quem mantém o monitor das NRs.',
      );
    } catch (_) {
      await _registrarMensagem(
        'Algo deu errado durante a verificação. Tente novamente mais tarde.',
      );
    } finally {
      _verificando = false;
      _avisar();
    }
  }

  /// Passa a verificar sozinho a cada [Config.intervaloVerificacao]
  /// enquanto o app estiver aberto. Não faz uma verificação imediata —
  /// para isso, chame [verificarAgora] (por exemplo, ao abrir o app).
  void iniciarVerificacaoPeriodica() {
    _timer?.cancel();
    _timer = Timer.periodic(Config.intervaloVerificacao, (_) {
      verificarAgora();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    _descartado = true;
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Internos
  // -------------------------------------------------------------------------

  /// Decodifica o corpo do feed. Lança [FormatException] se o JSON não
  /// tiver o formato esperado `{geradoEm, normas: [...]}`.
  List<FeedNorma> _decodificarFeed(List<int> bytes) {
    try {
      // Decodifica como UTF-8 explicitamente: se o servidor não declarar
      // o charset, os acentos dos títulos quebrariam.
      final decodificado = jsonDecode(utf8.decode(bytes));
      if (decodificado is! Map<String, dynamic>) {
        throw const FormatException('feed não é um objeto JSON');
      }
      final lista = decodificado['normas'];
      if (lista is! List) {
        throw const FormatException('feed sem a lista "normas"');
      }
      final itens = <FeedNorma>[];
      for (final item in lista) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('item do feed não é um objeto JSON');
        }
        final feedNorma = FeedNorma.fromJson(item);
        // Sem hash não dá para comparar; ignora o item em vez de gerar
        // um falso "mudou" na próxima verificação.
        if (feedNorma.hash.isNotEmpty) itens.add(feedNorma);
      }
      if (itens.isEmpty) {
        throw const FormatException('feed sem nenhuma norma válida');
      }
      return itens;
    } on FormatException {
      rethrow;
    } catch (_) {
      // Ex.: "id" vindo como texto quebra o cast em FeedNorma.fromJson.
      throw const FormatException('feed em formato inesperado');
    }
  }

  /// Hashes salvos no aparelho, ou `null` se ainda não há base (primeira
  /// verificação — inclusive se a base salva estiver corrompida, caso em
  /// que ela é recriada em silêncio, sem notificar).
  Map<String, String>? _hashesSalvos() {
    final bruto = _prefs.getString(Config.chaveHashes);
    if (bruto == null || bruto.isEmpty) return null;
    try {
      final decodificado = jsonDecode(bruto);
      if (decodificado is! Map) return null;
      return decodificado.map(
        (chave, valor) => MapEntry(chave.toString(), valor.toString()),
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> _compararENotificar(List<FeedNorma> itens) async {
    final salvos = _hashesSalvos();
    final primeiraVerificacao = salvos == null;
    final baseAnterior = salvos ?? const <String, String>{};

    final alteradas = <FeedNorma>[];
    // Mescla com a base anterior em vez de substituir: se o feed vier
    // temporariamente sem alguma NR, o hash dela não se perde (e ela não
    // vira um falso "mudou" quando voltar).
    final novaBase = Map<String, String>.from(baseAnterior);
    for (final item in itens) {
      novaBase['${item.id}'] = item.hash;
      if (!primeiraVerificacao && baseAnterior['${item.id}'] != item.hash) {
        alteradas.add(item);
      }
    }

    // Grava a nova base ANTES de notificar: se algo falhar no meio, a
    // próxima verificação não repete a mesma notificação.
    await _prefs.setString(Config.chaveHashes, jsonEncode(novaBase));
    _ultimaVerificacao = DateTime.now();
    await _prefs.setString(
      Config.chaveUltimaVerificacao,
      _ultimaVerificacao!.toIso8601String(),
    );

    final seguidasAlteradas = <Norma>[];
    var falhasDeNotificacao = 0;
    for (final item in alteradas) {
      Norma? norma;
      for (final candidata in _normas) {
        if (candidata.id == item.id) {
          norma = candidata;
          break;
        }
      }
      if (norma == null || !_followStore.estaSeguindo(norma)) continue;
      seguidasAlteradas.add(norma);
      try {
        await _notifications.notificarAtualizacao(norma);
      } catch (_) {
        // Uma notificação que falha não pode derrubar a verificação.
        falhasDeNotificacao++;
      }
    }

    await _registrarMensagem(
      _mensagemDeResultado(
        totalNoFeed: itens.length,
        primeiraVerificacao: primeiraVerificacao,
        alteradas: alteradas,
        seguidasAlteradas: seguidasAlteradas,
        falhasDeNotificacao: falhasDeNotificacao,
      ),
    );
  }

  String _mensagemDeResultado({
    required int totalNoFeed,
    required bool primeiraVerificacao,
    required List<FeedNorma> alteradas,
    required List<Norma> seguidasAlteradas,
    required int falhasDeNotificacao,
  }) {
    if (primeiraVerificacao) {
      return 'Base de verificação criada com $totalNoFeed normas. Daqui em '
          'diante, se uma NR que você segue mudar na página oficial, você '
          'recebe uma notificação.';
    }
    if (alteradas.isEmpty) {
      return 'Verificação concluída: nenhuma NR mudou desde a última '
          'verificação.';
    }
    if (seguidasAlteradas.isEmpty) {
      final codigos = alteradas.map((item) => 'NR-${item.id}').join(', ');
      final singular = alteradas.length == 1;
      return 'Verificação concluída: $codigos '
          '${singular ? 'mudou' : 'mudaram'} na página oficial, mas você '
          'não segue ${singular ? 'essa norma' : 'essas normas'}, então '
          'nenhuma notificação foi enviada.';
    }
    final codigos = seguidasAlteradas.map((norma) => norma.codigo).join(', ');
    final singular = seguidasAlteradas.length == 1;
    final base = 'Verificação concluída: $codigos '
        '${singular ? 'foi atualizada' : 'foram atualizadas'} na página '
        'oficial.';
    if (falhasDeNotificacao == 0) {
      return '$base Você foi notificado.';
    }
    return '$base Não foi possível exibir a notificação no aparelho.';
  }

  Future<void> _registrarMensagem(String mensagem) async {
    _ultimaMensagem = mensagem;
    try {
      await _prefs.setString(Config.chaveUltimaMensagem, mensagem);
    } catch (_) {
      // A mensagem continua visível nesta sessão mesmo se não salvar.
    }
    _avisar();
  }

  void _avisar() {
    if (!_descartado) notifyListeners();
  }
}
