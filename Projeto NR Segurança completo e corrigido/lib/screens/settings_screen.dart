import 'package:flutter/material.dart';

import '../config.dart';
import '../models/norma.dart';
import '../services/follow_store.dart';
import '../services/notification_service.dart';
import '../services/update_service.dart';

/// Ajustes: permissão de notificações, normas seguidas, verificação de
/// atualizações e explicação dos limites das notificações locais.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.normas,
    required this.followStore,
    required this.updateService,
    required this.notificationService,
  });

  final List<Norma> normas;
  final FollowStore followStore;
  final UpdateService updateService;
  final NotificationService notificationService;

  String _formatarDataHora(DateTime data) {
    String dois(int valor) => valor.toString().padLeft(2, '0');
    return '${dois(data.day)}/${dois(data.month)}/${data.year} '
        'às ${dois(data.hour)}:${dois(data.minute)}';
  }

  void _avisar(BuildContext context, String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(texto)),
    );
  }

  Future<void> _pedirPermissao(BuildContext context) async {
    final permitido = await notificationService.pedirPermissao();
    if (!context.mounted) return;
    _avisar(
      context,
      permitido
          ? 'Notificações permitidas.'
          : 'Permissão negada. Você pode ativá-la nos ajustes do sistema.',
    );
  }

  Future<void> _notificacaoDeTeste(BuildContext context) async {
    await notificationService.pedirPermissao();
    await notificationService.notificarTeste();
    if (!context.mounted) return;
    _avisar(context, 'Notificação de teste enviada.');
  }

  Widget _tituloSecao(BuildContext context, String titulo) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Text(
        titulo,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final totalVigentes = normas.where((n) => n.vigente).length;

    return AnimatedBuilder(
      animation: Listenable.merge([followStore, updateService]),
      builder: (context, _) {
        final ultimaVerificacao = updateService.ultimaVerificacao;
        final ultimaMensagem = updateService.ultimaMensagem;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Avisos',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0A2540),
                ),
              ),
            ),
            const Text(
              'Notificações de atualização das normas que você segue.',
              style: TextStyle(color: Color(0xFF8A9BAE)),
            ),
            _tituloSecao(context, 'Notificações'),
            FilledButton.icon(
              onPressed: () => _pedirPermissao(context),
              icon: const Icon(Icons.notifications),
              label: const Text('Pedir permissão de notificações'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _notificacaoDeTeste(context),
              icon: const Icon(Icons.notification_add_outlined),
              label: const Text('Enviar notificação de teste'),
            ),
            _tituloSecao(context, 'Normas seguidas'),
            Text(
              'Você segue ${followStore.quantidade} norma(s) e será '
              'avisado quando alguma delas for atualizada.',
              style: tema.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () async {
                await followStore.seguirTodas(normas);
                await notificationService.pedirPermissao();
                if (!context.mounted) return;
                _avisar(
                  context,
                  'Agora você segue todas as $totalVigentes normas vigentes.',
                );
              },
              icon: const Icon(Icons.notifications_active),
              label: Text('Seguir todas as vigentes ($totalVigentes)'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: followStore.quantidade == 0
                  ? null
                  : () async {
                      await followStore.deixarDeSeguirTodas();
                      if (!context.mounted) return;
                      _avisar(context, 'Você deixou de seguir todas as normas.');
                    },
              icon: const Icon(Icons.notifications_off),
              label: const Text('Deixar de seguir todas'),
            ),
            _tituloSecao(context, 'Atualizações das normas'),
            if (!Config.feedConfigurado)
              Card(
                color: tema.colorScheme.errorContainer,
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber,
                        color: tema.colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'O feed de atualizações ainda não foi configurado '
                          '(Config.feedUrl). A verificação não vai encontrar '
                          'mudanças até ele ser publicado.',
                          style: TextStyle(
                            color: tema.colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            FilledButton.icon(
              onPressed: updateService.verificando
                  ? null
                  : () => updateService.verificarAgora(),
              icon: updateService.verificando
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              label: Text(
                updateService.verificando
                    ? 'Verificando...'
                    : 'Verificar agora',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              ultimaVerificacao == null
                  ? 'Última verificação: nunca.'
                  : 'Última verificação: '
                      '${_formatarDataHora(ultimaVerificacao)}.',
              style: tema.textTheme.bodyMedium,
            ),
            if (ultimaMensagem != null && ultimaMensagem.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  ultimaMensagem,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            _tituloSecao(context, 'Como funcionam os avisos'),
            Text(
              'As notificações são locais: o próprio aparelho verifica o '
              'feed de atualizações periodicamente enquanto o app está '
              'aberto (e ao abrir o app) e avisa se alguma norma seguida '
              'mudou na página oficial.\n\n'
              'Com o app fechado, a verificação em segundo plano é '
              'limitada no iOS e no Windows — o sistema pode adiar ou '
              'impedir a checagem. Por isso, o aviso pode chegar só na '
              'próxima vez que você abrir o app.\n\n'
              'Um aviso instantâneo, no momento em que a norma muda, '
              'exigiria um servidor enviando push pela APNs (Apple) ou '
              'pelo FCM (Google), com conta de desenvolvedor. Este app '
              'não usa esse serviço.',
              style: tema.textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}
