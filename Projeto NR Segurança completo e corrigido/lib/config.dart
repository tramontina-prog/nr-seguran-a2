/// Configurações centrais do app "NR Segurança".
class Config {
  Config._();

  // ---------------------------------------------------------------------------
  // Feed de atualizações (CONFIGURE AQUI)
  // ---------------------------------------------------------------------------

  /// URL do feed JSON gerado pelo monitor (`server/monitor_nrs.py`).
  ///
  /// Troque este placeholder pela URL pública onde você hospedar o
  /// `feed.json`, por exemplo:
  /// `https://seu-dominio.com.br/nr-seguranca/feed.json`
  ///
  /// Enquanto estiver com o placeholder, "Verificar agora" vai avisar que
  /// o feed ainda não foi configurado.
  static const String feedUrl = 'https://example.com/nr-seguranca/feed.json';

  static bool get feedConfigurado => !feedUrl.contains('example.com');

  // ---------------------------------------------------------------------------
  // Fontes oficiais / externas
  // ---------------------------------------------------------------------------

  /// Página oficial das Normas Regulamentadoras no gov.br.
  /// Usamos a mesma URL para todas as NRs (não inventamos links individuais).
  static const String urlOficial =
      'https://www.gov.br/trabalho-e-emprego/pt-br/assuntos/inspecao-do-trabalho/'
      'seguranca-e-saude-no-trabalho/ctpp-nrs/normas-regulamentadoras-nrs';

  /// Muse na web. Não existe API pública para embutir o Muse pessoal
  /// dentro de um app de terceiros; o botão "Perguntar ao Muse" copia a
  /// pergunta com contexto e abre este endereço no navegador.
  static const String urlClaude = 'https://muse.ai';

  // ---------------------------------------------------------------------------
  // Verificação de atualizações
  // ---------------------------------------------------------------------------

  /// De quanto em quanto tempo verificar o feed enquanto o app está aberto.
  static const Duration intervaloVerificacao = Duration(hours: 6);

  // Chaves do SharedPreferences.
  static const String chaveSeguidas = 'normas_seguidas';
  static const String chaveHashes = 'hashes_conhecidos';
  static const String chaveUltimaVerificacao = 'ultima_verificacao';
  static const String chaveUltimaMensagem = 'ultima_mensagem_verificacao';
}
