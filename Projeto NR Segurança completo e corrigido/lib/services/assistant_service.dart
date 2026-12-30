import 'dart:math' as math;

import '../models/norma.dart';

/// Resposta do assistente offline: texto pronto para exibir e as fontes
/// citadas (no formato "NR-35 · Pontos de atenção").
class RespostaAssistente {
  const RespostaAssistente({required this.texto, required this.fontes});

  final String texto;
  final List<String> fontes;
}

/// Assistente offline do app: responde perguntas buscando no conteúdo
/// embutido das NRs (resumo + seções de cada norma).
///
/// Não usa rede e não inventa conteúdo: a resposta é montada com trechos
/// do próprio conteúdo do app, sempre citando a fonte (norma e seção) e
/// terminando com o aviso de que vale o texto oficial no gov.br. Se nada
/// relevante for encontrado, diz isso honestamente e sugere reformular a
/// pergunta ou usar o botão "Perguntar ao Muse".
///
/// Como a busca funciona:
/// - Pergunta e conteúdo são normalizados (minúsculas, sem acentos) e as
///   palavras vazias do português ("de", "que", "qual"...) são removidas.
/// - Cada seção é pontuada pela sobreposição de termos com a pergunta;
///   termos raros (que aparecem em poucas NRs) pesam mais que termos
///   comuns, e termos do título da norma pesam o triplo.
/// - Se a pergunta cita uma norma ("NR-35", "nr 35"), ela ganha um reforço
///   forte; a norma de [contexto] (ex.: a tela de detalhe aberta) ganha um
///   reforço menor, para perguntas vagas como "e os treinamentos?".
class AssistantService {
  AssistantService(this.normas) : _indice = _Indice.construir(normas);

  final List<Norma> normas;
  final _Indice _indice;

  /// Reforço de pontuação para a norma citada na pergunta ("NR-35").
  static const double _reforcoCodigoCitado = 30;

  /// Reforço para a norma de contexto. Menor que o da citação explícita,
  /// para uma pergunta forte sobre outro tema ainda encontrar a NR certa.
  static const double _reforcoContexto = 6;

  RespostaAssistente responder(String pergunta, {Norma? contexto}) {
    if (normas.isEmpty) return _naoEncontrou();

    final codigosCitados = _codigosCitados(pergunta);
    final termos = _termosDaPergunta(pergunta, codigosCitados);

    // Pergunta vazia ou só com palavras vazias: sem norma citada nem
    // contexto, não há o que buscar.
    if (termos.isEmpty && codigosCitados.isEmpty && contexto == null) {
      return _naoEncontrou();
    }

    // Pontua todas as seções de todas as normas.
    final candidatas = <_SecaoPontuada>[];
    var algumTermoCasou = false;
    for (final indexada in _indice.normas) {
      final norma = indexada.norma;
      var reforco = 0.0;
      if (codigosCitados.contains(norma.id)) reforco += _reforcoCodigoCitado;
      if (contexto != null && contexto.id == norma.id) {
        reforco += _reforcoContexto;
      }

      // Termos do título pesam mais e contam para o "Resumo", que é a
      // seção que representa a norma como um todo.
      var pontosTitulo = 0.0;
      termos.forEach((termo, peso) {
        if (indexada.termosTitulo.contains(termo)) {
          algumTermoCasou = true;
          pontosTitulo += peso * _pesoTermo(termo) * 3;
        }
      });

      for (final secao in indexada.secoes) {
        var pontos = reforco;
        if (secao.nome == 'Resumo') pontos += pontosTitulo;
        termos.forEach((termo, peso) {
          final frequencia = secao.frequencias[termo];
          if (frequencia != null) {
            algumTermoCasou = true;
            // Repetição conta um pouco, com teto para uma seção longa
            // não vencer só por repetir a palavra.
            pontos += peso *
                _pesoTermo(termo) *
                (1 + 0.3 * math.min(frequencia - 1, 3));
          }
        });
        if (pontos > 0) {
          candidatas.add(_SecaoPontuada(secao: secao, pontos: pontos));
        }
      }
    }

    // Tinha termos de verdade, mas nenhum casou com o conteúdo e nenhuma
    // norma foi citada: melhor admitir do que responder qualquer coisa
    // (mesmo havendo contexto).
    if (termos.isNotEmpty && !algumTermoCasou && codigosCitados.isEmpty) {
      return _naoEncontrou();
    }
    if (candidatas.isEmpty) return _naoEncontrou();

    candidatas.sort((a, b) {
      final porPontos = b.pontos.compareTo(a.pontos);
      if (porPontos != 0) return porPontos;
      final porNorma = a.secao.norma.id.compareTo(b.secao.norma.id);
      if (porNorma != 0) return porNorma;
      return a.secao.ordem.compareTo(b.secao.ordem);
    });

    // Top 2-3 seções, no máximo 2 da mesma norma (para uma pergunta que
    // cita duas NRs mostrar as duas) e descartando o que for fraco demais
    // perto da melhor seção.
    final melhorPontuacao = candidatas.first.pontos;
    final selecionadas = <_SecaoPontuada>[];
    final porNorma = <int, int>{};
    for (final candidata in candidatas) {
      if (selecionadas.length >= 3) break;
      if (selecionadas.isNotEmpty &&
          candidata.pontos < melhorPontuacao * 0.25) {
        continue;
      }
      final id = candidata.secao.norma.id;
      if ((porNorma[id] ?? 0) >= 2) continue;
      porNorma[id] = (porNorma[id] ?? 0) + 1;
      selecionadas.add(candidata);
    }

    return _montarResposta(selecionadas, termos);
  }

  // -------------------------------------------------------------------------
  // Montagem da resposta
  // -------------------------------------------------------------------------

  RespostaAssistente _montarResposta(
    List<_SecaoPontuada> selecionadas,
    Map<String, double> termos,
  ) {
    final normasCitadas = <Norma>[];
    for (final selecionada in selecionadas) {
      final norma = selecionada.secao.norma;
      if (!normasCitadas.any((citada) => citada.id == norma.id)) {
        normasCitadas.add(norma);
      }
    }

    final buffer = StringBuffer();
    if (normasCitadas.length == 1) {
      final norma = normasCitadas.single;
      buffer.write(
        'Encontrei isto no conteúdo do app sobre a ${norma.codigo} — '
        '${norma.titulo}${norma.vigente ? '' : ' (revogada)'}:',
      );
    } else {
      buffer.write('Encontrei isto no conteúdo do app:');
    }

    final fontes = <String>[];
    for (final selecionada in selecionadas) {
      final secao = selecionada.secao;
      final fonte = '${secao.norma.codigo} · ${secao.nome}';
      if (!fontes.contains(fonte)) fontes.add(fonte);
      buffer
        ..write('\n\n$fonte\n')
        ..write(_trechoRelevante(secao, termos));
    }

    buffer.write(
      '\n\nAviso: isto é um resumo em linguagem simples, montado a partir '
      'do conteúdo do app. O que vale é o texto oficial da norma no '
      'gov.br — confira lá antes de tomar qualquer decisão.',
    );

    return RespostaAssistente(texto: buffer.toString(), fontes: fontes);
  }

  RespostaAssistente _naoEncontrou() {
    return const RespostaAssistente(
      texto: 'Não encontrei nada sobre isso no conteúdo das NRs dentro do '
          'app. Tente reformular a pergunta com outras palavras (por '
          'exemplo, citando o número da norma, como "NR-35") ou use o '
          'botão "Perguntar ao Muse" para uma resposta mais ampla.',
      fontes: [],
    );
  }

  /// Extrai da seção as frases/itens mais relevantes para a pergunta
  /// (no máximo 2). Se nenhum trecho casar com os termos (ex.: pergunta
  /// vaga sobre a norma de contexto), devolve o começo da seção.
  String _trechoRelevante(_SecaoIndexada secao, Map<String, double> termos) {
    final partes = _partesDoTexto(secao.texto);
    if (partes.isEmpty) return secao.texto.trim();

    final pontuadas = <_PartePontuada>[];
    for (var i = 0; i < partes.length; i++) {
      final tokens = _tokenizar(partes[i]).toSet();
      var pontos = 0.0;
      termos.forEach((termo, peso) {
        if (tokens.contains(termo)) pontos += peso * _pesoTermo(termo);
      });
      if (pontos > 0) {
        pontuadas.add(
          _PartePontuada(indice: i, texto: partes[i], pontos: pontos),
        );
      }
    }

    final List<String> escolhidas;
    if (pontuadas.isEmpty) {
      escolhidas = [];
      var tamanho = 0;
      for (final parte in partes) {
        if (escolhidas.isNotEmpty && tamanho + parte.length > 420) break;
        escolhidas.add(parte);
        tamanho += parte.length;
      }
    } else {
      pontuadas.sort((a, b) => b.pontos.compareTo(a.pontos));
      final melhores = pontuadas.take(2).toList()
        ..sort((a, b) => a.indice.compareTo(b.indice));
      escolhidas = melhores.map((parte) => parte.texto).toList();
    }

    final String trecho;
    if (secao.nome == 'Principais obrigações') {
      trecho = escolhidas.map((item) => '• $item').join('\n');
    } else {
      trecho = escolhidas.join(' ');
    }
    return _cortar(trecho, 700);
  }

  /// Quebra o texto em linhas e, nas linhas longas, em frases.
  List<String> _partesDoTexto(String texto) {
    final partes = <String>[];
    for (final linhaBruta in texto.split('\n')) {
      final linha = linhaBruta.trim();
      if (linha.isEmpty) continue;
      if (linha.length <= 280) {
        partes.add(linha);
        continue;
      }
      // Divide depois de ". " (ponto seguido de espaço), sem quebrar
      // números como "1,5" ou "2.0".
      final atual = StringBuffer();
      for (var i = 0; i < linha.length; i++) {
        atual.write(linha[i]);
        if (linha[i] == '.' &&
            i + 1 < linha.length &&
            linha[i + 1] == ' ') {
          final frase = atual.toString().trim();
          if (frase.isNotEmpty) partes.add(frase);
          atual.clear();
          i++; // pula o espaço
        }
      }
      final resto = atual.toString().trim();
      if (resto.isNotEmpty) partes.add(resto);
    }
    return partes;
  }

  String _cortar(String texto, int maximo) {
    if (texto.length <= maximo) return texto;
    final corte = texto.lastIndexOf(' ', maximo);
    final fim = corte > 0 ? corte : maximo;
    return '${texto.substring(0, fim).trim()}…';
  }

  // -------------------------------------------------------------------------
  // Termos da pergunta
  // -------------------------------------------------------------------------

  /// Números de NR citados na pergunta: "NR-35", "nr 35", "norma 35".
  Set<int> _codigosCitados(String pergunta) {
    final normalizada = _normalizar(pergunta);
    final codigos = <int>{};
    for (final padrao in [
      RegExp(r'\bnr\s*-?\s*(\d{1,2})\b'),
      RegExp(r'\bnorma\s+(\d{1,2})\b'),
    ]) {
      for (final achado in padrao.allMatches(normalizada)) {
        final numero = int.tryParse(achado.group(1) ?? '');
        if (numero != null && numero >= 1 && numero <= 38) {
          codigos.add(numero);
        }
      }
    }
    return codigos;
  }

  /// Termos úteis da pergunta com peso (1.0; expansões de siglas, 0.5).
  Map<String, double> _termosDaPergunta(
    String pergunta,
    Set<int> codigosCitados,
  ) {
    final termos = <String, double>{};
    for (final token in _tokenizar(pergunta)) {
      // O número da NR citada já vira reforço; como termo solto ele só
      // casaria com números qualquer no texto.
      if (codigosCitados.contains(int.tryParse(token))) continue;
      termos[token] = 1.0;
    }
    // Siglas comuns expandidas, para "EPI" achar "equipamento de proteção
    // individual" mesmo se o texto não usar a sigla.
    for (final termo in termos.keys.toList()) {
      final expansao = _expansoesDeSiglas[termo];
      if (expansao == null) continue;
      for (final expandido in expansao) {
        termos.putIfAbsent(expandido, () => 0.5);
      }
    }
    return termos;
  }

  /// Peso de um termo: quanto mais rara a palavra entre as NRs, mais ela
  /// ajuda a identificar a norma certa.
  double _pesoTermo(String termo) {
    final emQuantasNormas = _indice.frequenciaDocumentos[termo] ?? 0;
    if (emQuantasNormas == 0) return 0;
    return math.log(1 + normas.length / (1 + emQuantasNormas));
  }
}

// ---------------------------------------------------------------------------
// Índice do conteúdo embutido
// ---------------------------------------------------------------------------

class _Indice {
  _Indice({required this.normas, required this.frequenciaDocumentos});

  final List<_NormaIndexada> normas;

  /// Termo -> em quantas normas ele aparece (para pesar termos raros).
  final Map<String, int> frequenciaDocumentos;

  static _Indice construir(List<Norma> normas) {
    final indexadas = <_NormaIndexada>[];
    final frequenciaDocumentos = <String, int>{};

    for (final norma in normas) {
      final secoes = <_SecaoIndexada>[
        _SecaoIndexada(
          norma: norma,
          nome: 'Resumo',
          texto: norma.resumo,
          // A situação entra no índice (não no texto exibido) para
          // "a NR-2 está revogada?" casar com o resumo dela.
          textoParaIndice: '${norma.resumo} ${norma.situacao}',
          ordem: 0,
        ),
      ];
      var ordem = 1;
      norma.secoes.forEach((nome, texto) {
        secoes.add(
          _SecaoIndexada(
            norma: norma,
            nome: nome,
            texto: texto,
            textoParaIndice: texto,
            ordem: ordem++,
          ),
        );
      });

      final termosTitulo = _tokenizar(norma.titulo).toSet();
      indexadas.add(
        _NormaIndexada(
          norma: norma,
          termosTitulo: termosTitulo,
          secoes: secoes,
        ),
      );

      final termosDaNorma = <String>{...termosTitulo};
      for (final secao in secoes) {
        termosDaNorma.addAll(secao.frequencias.keys);
      }
      for (final termo in termosDaNorma) {
        frequenciaDocumentos[termo] =
            (frequenciaDocumentos[termo] ?? 0) + 1;
      }
    }

    return _Indice(
      normas: indexadas,
      frequenciaDocumentos: frequenciaDocumentos,
    );
  }
}

class _NormaIndexada {
  _NormaIndexada({
    required this.norma,
    required this.termosTitulo,
    required this.secoes,
  });

  final Norma norma;
  final Set<String> termosTitulo;
  final List<_SecaoIndexada> secoes;
}

class _SecaoIndexada {
  _SecaoIndexada({
    required this.norma,
    required this.nome,
    required this.texto,
    required String textoParaIndice,
    required this.ordem,
  }) : frequencias = _contarTermos(textoParaIndice);

  final Norma norma;
  final String nome;

  /// Texto original da seção, do jeito que aparece na resposta.
  final String texto;

  /// Posição da seção na norma (desempate estável na ordenação).
  final int ordem;

  /// Termo normalizado -> quantas vezes aparece na seção.
  final Map<String, int> frequencias;

  static Map<String, int> _contarTermos(String texto) {
    final contagem = <String, int>{};
    for (final token in _tokenizar(texto)) {
      contagem[token] = (contagem[token] ?? 0) + 1;
    }
    return contagem;
  }
}

class _SecaoPontuada {
  const _SecaoPontuada({required this.secao, required this.pontos});

  final _SecaoIndexada secao;
  final double pontos;
}

class _PartePontuada {
  const _PartePontuada({
    required this.indice,
    required this.texto,
    required this.pontos,
  });

  final int indice;
  final String texto;
  final double pontos;
}

// ---------------------------------------------------------------------------
// Normalização de texto em português
// ---------------------------------------------------------------------------

const Map<String, String> _semAcento = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ç': 'c', 'ñ': 'n',
};

/// Minúsculas e sem acentos: "Proteção" -> "protecao".
String _normalizar(String texto) {
  final buffer = StringBuffer();
  for (final caractere in texto.toLowerCase().split('')) {
    buffer.write(_semAcento[caractere] ?? caractere);
  }
  return buffer.toString();
}

/// Palavras vazias do português (já normalizadas): não ajudam a achar a
/// norma certa. "nr"/"norma" também saem — o número citado é tratado à
/// parte, como reforço.
const Set<String> _palavrasVazias = {
  'a', 'o', 'as', 'os', 'um', 'uma', 'uns', 'umas',
  'de', 'do', 'da', 'dos', 'das', 'em', 'no', 'na', 'nos', 'nas',
  'por', 'pelo', 'pela', 'pelos', 'pelas', 'para', 'pra', 'com', 'sem',
  'que', 'qual', 'quais', 'quando', 'onde', 'como', 'quem', 'porque',
  'se', 'ao', 'aos', 'sao', 'foi', 'ser', 'estar', 'esta', 'estao',
  'tem', 'ter', 'sobre', 'entre', 'ate', 'apos', 'antes', 'durante',
  'tambem', 'ja', 'ainda', 'mais', 'menos', 'muito', 'muita',
  'pode', 'podem', 'deve', 'devem', 'precisa', 'preciso',
  'quero', 'queria', 'saber', 'fala', 'fale', 'diz', 'diga',
  'explica', 'explique', 'me', 'te', 'lhe',
  'isso', 'isto', 'aquilo', 'esse', 'essa', 'este', 'esses', 'essas',
  'estes', 'estas', 'aquele', 'aquela',
  'meu', 'minha', 'seu', 'sua', 'nosso', 'nossa',
  'norma', 'normas', 'regulamentadora', 'regulamentadoras', 'nr',
  'respeito', 'acerca', 'favor', 'obrigado', 'obrigada', 'ola', 'oi',
};

/// Expansão de siglas comuns da área, já normalizadas e no singular.
const Map<String, List<String>> _expansoesDeSiglas = {
  'epi': ['equipamento', 'protecao', 'individual'],
  'cipa': ['comissao', 'interna', 'prevencao', 'acidente'],
  'sesmt': [
    'servico',
    'especializado',
    'engenharia',
    'seguranca',
    'medicina',
    'trabalho',
  ],
  'pcmso': ['programa', 'controle', 'medico', 'saude', 'ocupacional'],
  'pgr': ['programa', 'gerenciamento', 'risco'],
};

/// Quebra o texto em termos úteis: normalizados, sem palavras vazias e
/// com plural simplificado ("obrigações" e "obrigação" viram o mesmo
/// termo). É uma simplificação de propósito — sem rede e sem biblioteca
/// de stemming, cobre o caso mais comum do português.
List<String> _tokenizar(String texto) {
  return _normalizar(texto)
      .split(RegExp(r'[^a-z0-9]+'))
      .where((token) => token.length >= 2 && !_palavrasVazias.contains(token))
      .map(_singular)
      .toList();
}

String _singular(String token) {
  if (token.endsWith('coes')) {
    return '${token.substring(0, token.length - 4)}cao';
  }
  if (token.endsWith('oes')) {
    return '${token.substring(0, token.length - 3)}ao';
  }
  if (token.endsWith('s') && token.length > 3) {
    return token.substring(0, token.length - 1);
  }
  return token;
}
