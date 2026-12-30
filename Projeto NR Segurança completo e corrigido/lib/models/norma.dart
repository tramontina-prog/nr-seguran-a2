/// Uma Norma Regulamentadora (NR) com conteúdo detalhado em linguagem simples.
///
/// Os textos vêm de `assets/nrs.json`, escritos para este app.
/// O texto que vale legalmente é o oficial, no gov.br.
class Norma {
  const Norma({
    required this.id,
    required this.titulo,
    required this.vigente,
    required this.resumo,
    required this.objetivo,
    required this.campoDeAplicacao,
    required this.principaisObrigacoes,
    required this.treinamentosEDocumentos,
    required this.pontosDeAtencao,
  });

  /// Número da norma (1 a 38).
  final int id;

  /// Título oficial da norma.
  final String titulo;

  /// `true` se vigente; `false` se revogada (NR-2 e NR-27).
  final bool vigente;

  /// Resumo curto em linguagem simples.
  final String resumo;

  // Seções detalhadas, também em linguagem simples.
  final String objetivo;
  final String campoDeAplicacao;
  final List<String> principaisObrigacoes;
  final String treinamentosEDocumentos;
  final String pontosDeAtencao;

  String get codigo => 'NR-$id';
  String get situacao => vigente ? 'Vigente' : 'Revogada';

  /// Seções nomeadas, na ordem em que aparecem na tela de detalhe.
  /// Usado também pelo assistente offline para citar a fonte da resposta.
  Map<String, String> get secoes => {
        'Objetivo': objetivo,
        'Campo de aplicação': campoDeAplicacao,
        'Principais obrigações': principaisObrigacoes.join('\n'),
        'Treinamentos e documentos': treinamentosEDocumentos,
        'Pontos de atenção': pontosDeAtencao,
      };

  factory Norma.fromJson(Map<String, dynamic> json) {
    final secoes = json['secoes'] as Map<String, dynamic>;
    return Norma(
      id: json['id'] as int,
      titulo: json['titulo'] as String,
      vigente: (json['situacao'] as String) == 'vigente',
      resumo: json['resumo'] as String,
      objetivo: secoes['objetivo'] as String,
      campoDeAplicacao: secoes['campoDeAplicacao'] as String,
      principaisObrigacoes:
          (secoes['principaisObrigacoes'] as List).cast<String>(),
      treinamentosEDocumentos: secoes['treinamentosEDocumentos'] as String,
      pontosDeAtencao: secoes['pontosDeAtencao'] as String,
    );
  }
}

/// Item do feed JSON gerado pelo monitor (`server/monitor_nrs.py`).
class FeedNorma {
  const FeedNorma({
    required this.id,
    required this.titulo,
    required this.situacao,
    required this.hash,
    this.atualizadoEm,
  });

  final int id;
  final String titulo;
  final String situacao;

  /// Hash/versão do item na página oficial. Se mudar, houve atualização.
  final String hash;
  final String? atualizadoEm;

  factory FeedNorma.fromJson(Map<String, dynamic> json) {
    return FeedNorma(
      id: json['id'] as int,
      titulo: json['titulo'] as String? ?? '',
      situacao: json['situacao'] as String? ?? '',
      hash: json['hash'] as String? ?? '',
      atualizadoEm: json['atualizadoEm'] as String?,
    );
  }
}
