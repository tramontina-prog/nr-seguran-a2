import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../models/norma.dart';
import '../services/assistant_service.dart';

const Color _azulMarinho = Color(0xFF0A2540);

class _Mensagem {
  const _Mensagem({
    required this.texto,
    required this.doUsuario,
    this.fontes = const [],
  });

  final String texto;
  final bool doUsuario;
  final List<String> fontes;
}

/// Assistente offline: responde com base no conteúdo resumido do app,
/// citando as fontes, e oferece o botão "Perguntar ao Muse" (copia a
/// pergunta com o contexto e abre o Muse no navegador).
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({
    super.key,
    required this.normas,
    required this.contexto,
    required this.aoMudarContexto,
  });

  final List<Norma> normas;
  final Norma? contexto;
  final void Function(Norma?) aoMudarContexto;

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  static const List<String> _sugestoes = [
    'O que é trabalho em altura?',
    'Quais EPIs a empresa deve fornecer?',
    'Quando a CIPA é obrigatória?',
    'O que é o PGR?',
  ];

  late final AssistantService _assistente;
  final TextEditingController _campo = TextEditingController();
  final ScrollController _rolagem = ScrollController();
  final List<_Mensagem> _mensagens = [
    const _Mensagem(
      texto: 'Olá! Pergunte sobre segurança do trabalho e as Normas '
          'Regulamentadoras. Posso responder com base no conteúdo do app '
          'ou preparar a pergunta para você colar no Muse.',
      doUsuario: false,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _assistente = AssistantService(widget.normas);
  }

  @override
  void didUpdateWidget(AssistantScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.contexto?.id != oldWidget.contexto?.id &&
        widget.contexto != null) {
      final norma = widget.contexto!;
      _mensagens.add(
        _Mensagem(
          texto: 'Contexto definido: ${norma.codigo} — ${norma.titulo}. '
              'Pergunte o que quiser sobre ela.',
          doUsuario: false,
        ),
      );
      _rolarParaOFim();
    }
  }

  @override
  void dispose() {
    _campo.dispose();
    _rolagem.dispose();
    super.dispose();
  }

  void _rolarParaOFim() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_rolagem.hasClients) {
        _rolagem.animateTo(
          _rolagem.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _enviar([String? textoPronto]) {
    final pergunta = (textoPronto ?? _campo.text).trim();
    if (pergunta.isEmpty) return;
    _campo.clear();

    final resposta = _assistente.responder(
      pergunta,
      contexto: widget.contexto,
    );

    setState(() {
      _mensagens.add(_Mensagem(texto: pergunta, doUsuario: true));
      _mensagens.add(
        _Mensagem(
          texto: resposta.texto,
          doUsuario: false,
          fontes: resposta.fontes,
        ),
      );
    });
    _rolarParaOFim();
  }

  /// Monta a pergunta (com o contexto da NR selecionada), copia para a
  /// área de transferência e abre o Muse no navegador para colar lá.
  Future<void> _perguntarAoMuse() async {
    var pergunta = _campo.text.trim();
    if (pergunta.isEmpty) {
      for (final mensagem in _mensagens.reversed) {
        if (mensagem.doUsuario) {
          pergunta = mensagem.texto;
          break;
        }
      }
    }
    if (pergunta.isEmpty) {
      pergunta = 'Explique esta norma de forma simples.';
    }

    final contexto = widget.contexto;
    final textoParaCopiar = contexto == null
        ? 'Sobre as Normas Regulamentadoras brasileiras de segurança do '
            'trabalho: $pergunta'
        : 'Sobre a ${contexto.codigo} (${contexto.titulo}), Norma '
            'Regulamentadora brasileira de segurança do trabalho '
            '(${contexto.situacao.toLowerCase()}).\n'
            'Resumo: ${contexto.resumo}\n\n'
            'Pergunta: $pergunta';

    await Clipboard.setData(ClipboardData(text: textoParaCopiar));
    if (!mounted) return;

    var abriu = false;
    try {
      abriu = await launchUrl(
        Uri.parse(Config.urlClaude),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      abriu = false;
    }
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          abriu
              ? 'Pergunta copiada! Cole no Muse para enviar.'
              : 'Pergunta copiada! Abra o Muse no navegador e cole para '
                  'enviar.',
        ),
      ),
    );
  }

  Widget _bolha(BuildContext context, _Mensagem mensagem) {
    final doUsuario = mensagem.doUsuario;
    return Align(
      alignment: doUsuario ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.all(12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.85,
        ),
        decoration: BoxDecoration(
          color: doUsuario ? _azulMarinho : Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: doUsuario
              ? null
              : const [
                  BoxShadow(
                    color: Color(0x140A2540),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              mensagem.texto,
              style: TextStyle(
                color: doUsuario ? Colors.white : const Color(0xFF2C415A),
                height: 1.4,
              ),
            ),
            if (mensagem.fontes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Fontes: ${mensagem.fontes.join(' · ')}',
                style: const TextStyle(
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  color: Color(0xFF8A9BAE),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2E7CF6), Color(0xFF7B3FF2)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.auto_awesome,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Assistente',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: _azulMarinho,
                          ),
                        ),
                        Text(
                          'Tire dúvidas sobre as normas',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF8A9BAE),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<Norma?>(
                // initialValue só vale na criação; a key força recriar
                // quando o contexto muda vindo da tela de detalhe.
                key: ValueKey(widget.contexto?.id),
                initialValue: widget.contexto,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Contexto da pergunta',
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
                items: [
                  const DropdownMenuItem<Norma?>(
                    value: null,
                    child: Text('Sem contexto específico'),
                  ),
                  for (final norma in widget.normas)
                    DropdownMenuItem<Norma?>(
                      value: norma,
                      child: Text(
                        '${norma.codigo} — ${norma.titulo}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: widget.aoMudarContexto,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: _rolagem,
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: _mensagens.length,
            itemBuilder: (context, indice) =>
                _bolha(context, _mensagens[indice]),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final sugestao in _sugestoes)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    label: Text(sugestao),
                    backgroundColor: Colors.white,
                    onPressed: () => _enviar(sugestao),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _campo,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _enviar(),
                      decoration: InputDecoration(
                        hintText: 'Pergunte sobre as normas...',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: () => _enviar(),
                    icon: const Icon(Icons.send),
                    tooltip: 'Enviar',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Botão gradiente azul/roxo, como no mockup.
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2E7CF6), Color(0xFF7B3FF2)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _perguntarAoMuse,
                    borderRadius: BorderRadius.circular(12),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.auto_awesome,
                            color: Colors.white,
                            size: 18,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Perguntar ao Muse',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'O assistente offline usa o conteúdo resumido do app e o '
                'Muse pode cometer erros. Confira sempre a norma oficial.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Color(0xFF8A9BAE)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
