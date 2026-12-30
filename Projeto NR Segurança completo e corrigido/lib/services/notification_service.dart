import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/norma.dart';

/// Notificações locais do app (iOS, macOS, Windows e Android).
///
/// IMPORTANTE: são notificações **locais**, disparadas pelo próprio
/// aparelho depois que o app detecta mudança no feed. Push instantâneo de
/// verdade exigiria servidor + APNs (Apple) / FCM (Google) e conta de
/// desenvolvedor — veja o README.
class NotificationService {
  NotificationService() : _plugin = FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _inicializado = false;

  Future<void> inicializar() async {
    if (_inicializado) return;

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const windows = WindowsInitializationSettings(
      appName: 'NR Segurança',
      appUserModelId: 'br.com.luiz.nrseguranca',
      // GUID fixo do app no Windows (pode gerar outro, mas mantenha estável).
      guid: '8f2c4a10-3b7e-4d5a-9c1f-2e6b8a0d4f57',
      // App sem identidade MSIX: o grupo permite remover/atualizar
      // notificações já exibidas no Windows (exigido nas versões novas).
      groupName: 'NR Segurança',
    );

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: android,
        iOS: darwin,
        macOS: darwin,
        windows: windows,
      ),
    );
    _inicializado = true;
  }

  /// Pede permissão de notificação ao sistema. Retorna `true` se permitido.
  Future<bool> pedirPermissao() async {
    await inicializar();

    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }

    final macos = _plugin.resolvePlatformSpecificImplementation<
        MacOSFlutterLocalNotificationsPlugin>();
    if (macos != null) {
      return await macos.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }

    // Windows não tem pedido de permissão equivalente neste plugin.
    return true;
  }

  Future<void> _mostrar(int id, String titulo, String corpo) async {
    await inicializar();
    const detalhes = NotificationDetails(
      android: AndroidNotificationDetails(
        'atualizacoes_nr',
        'Atualizações das NRs',
        channelDescription:
            'Avisa quando uma Norma Regulamentadora seguida é atualizada.',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
      macOS: DarwinNotificationDetails(),
      windows: WindowsNotificationDetails(),
    );
    await _plugin.show(
      id: id,
      title: titulo,
      body: corpo,
      notificationDetails: detalhes,
    );
  }

  /// Avisa que uma NR seguida mudou na página oficial.
  Future<void> notificarAtualizacao(Norma norma) {
    return _mostrar(
      1000 + norma.id,
      '${norma.codigo} atualizada',
      'A ${norma.codigo} (${norma.titulo}) mudou na página oficial do '
          'gov.br. Abra o app para ver.',
    );
  }

  /// Notificação de teste, para confirmar que está funcionando.
  Future<void> notificarTeste() {
    return _mostrar(
      1,
      'NR Segurança',
      'Notificação de teste: está funcionando! Você será avisado quando '
          'uma NR seguida mudar.',
    );
  }
}
