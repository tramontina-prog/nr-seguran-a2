import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../models/norma.dart';
import '../services/follow_store.dart';
import '../services/notification_service.dart';
import '../widgets/norma_tile.dart';

const Color _azulMarinho = Color(0xFF0A2540);
const Color _laranja = Color(0xFFFF7A00);

/// Detalhe de uma NR: resumo, cartões de seção em linguagem simples,
/// seguir/deixar de seguir, texto oficial e perguntar ao assistente.
///
/// Em tela estreita é aberto com Navigator.push (com AppBar e botão de
/// voltar). Em tela larga (>= 1100) o HomeScreen o embute na coluna
/// central: nesse caso não há AppBar nem pop ao perguntar ao assistente.
class NormaDetailScreen extends StatelessWidget {
  const NormaDetailScreen({
    super.key,
    required this.norma,
    required this.followStore,
    required this.notificationService,
    required this.aoPerguntarAssistente,
  });

  final Norma norma;
  final FollowStore followStore;
  final NotificationService notificationService;
  final void Function(Norma) aoPerguntarAssistente;

  Future<void> _alternarSeguir(BuildContext context) async {
    final jaSeguia = followStore.estaSeguindo(norma);
    await followStore.alternar(norma);
    if (!context.mounted) return;

    if (jaSeguia) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Você deixou de seguir a ${norma.codigo}.')),
      );
      return;
    }

    // Ao começar a seguir, pede a permissão de notificação.
    final permitido = await notificationService.pedirPermissao();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          permitido
              ? 'Você está seguindo a ${norma.codigo}. '
                  'Avisaremos quando ela for atualizada.'
              : 'Você está seguindo a ${norma.codigo}, mas as notificações '
                  'estão bloqueadas. Ative-as em Avisos para ser avisado.',
        ),
      ),
    );
  }

  Future<void> _abrirTextoOficial(BuildContext context) async {
    var abriu = false;
    try {
      abriu = await launchUrl(
        Uri.parse(Config.urlOficial),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      abriu = false;
    }
    if (!abriu && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não foi possível abrir o site oficial agora.'),
        ),
      );
    }
  }

  Widget _cartaoSecao({
    required IconData icone,
    required Color fundoIcone,
    required String titulo,
    required Widget conteudo,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: fundoIcone,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icone, color: _azulMarinho, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: _azulMarinho,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            conteudo,
          ],
        ),
      ),
    );
  }

  Widget _texto(String texto) {
    return Text(
      texto,
      style: const TextStyle(fontSize: 14, height: 1.45, color: Color(0xFF2C415A)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final embutido = MediaQuery.of(context).size.width >= 1100;
    final (icone, fundoIcone) = iconeDaNorma(norma);

    final corpo = ListenableBuilder(
      listenable: followStore,
      builder: (context, _) {
        final seguindo = followStore.estaSeguindo(norma);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: fundoIcone,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icone, color: _azulMarinho, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${norma.codigo} — ${norma.titulo}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: _azulMarinho,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SeloSituacao(norma: norma),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _texto(norma.resumo),
            if (!norma.vigente)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Card(
                  color: Color(0xFFF3E0E0),
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, color: Color(0xFF9E4A4A)),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Esta norma foi revogada e não está mais em '
                            'vigor. O conteúdo abaixo é apenas histórico.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            _cartaoSecao(
              icone: Icons.gps_fixed,
              fundoIcone: const Color(0xFFDCE8F5),
              titulo: 'Objetivo',
              conteudo: _texto(norma.objetivo),
            ),
            _cartaoSecao(
              icone: Icons.map_outlined,
              fundoIcone: const Color(0xFFDFF3E4),
              titulo: 'Campo de aplicação',
              conteudo: _texto(norma.campoDeAplicacao),
            ),
            _cartaoSecao(
              icone: Icons.checklist,
              fundoIcone: const Color(0xFFFFE3CC),
              titulo: 'Principais obrigações',
              conteudo: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final obrigacao in norma.principaisObrigacoes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.check_circle_outline,
                            size: 18,
                            color: _laranja,
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: _texto(obrigacao)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            _cartaoSecao(
              icone: Icons.school_outlined,
              fundoIcone: const Color(0xFFDCE8F5),
              titulo: 'Treinamentos e documentos',
              conteudo: _texto(norma.treinamentosEDocumentos),
            ),
            _cartaoSecao(
              icone: Icons.warning_amber_outlined,
              fundoIcone: const Color(0xFFFFF0C2),
              titulo: 'Pontos de atenção',
              conteudo: _texto(norma.pontosDeAtencao),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _alternarSeguir(context),
                style: FilledButton.styleFrom(
                  backgroundColor: seguindo
                      ? const Color(0xFF44586E)
                      : _laranja,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: Icon(
                  seguindo
                      ? Icons.notifications_off
                      : Icons.notifications_active,
                ),
                label: Text(
                  seguindo
                      ? 'Deixar de seguir esta norma'
                      : 'Seguir esta norma',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  aoPerguntarAssistente(norma);
                  if (!embutido) Navigator.of(context).pop();
                },
                icon: const Icon(Icons.smart_toy_outlined),
                label: const Text('Perguntar ao assistente sobre esta NR'),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _abrirTextoOficial(context),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('Ver texto completo (oficial, gov.br)'),
              ),
            ),
            const Text(
              'Este é um resumo em linguagem simples. O texto que vale '
              'legalmente é o oficial, publicado no gov.br.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8A9BAE)),
            ),
            const SizedBox(height: 16),
          ],
        );
      },
    );

    if (embutido) return corpo;
    return Scaffold(
      appBar: AppBar(title: Text(norma.codigo)),
      body: corpo,
    );
  }
}
