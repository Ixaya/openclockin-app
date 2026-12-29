/// Pantalla de fichaje: dos toques —el botón y la confirmación— con la hora del
/// servidor a la vista y el aviso de lo que quedó guardado sin red.
library;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../core/failures.dart';
import '../data/punch_queue.dart';
import '../models/server_status.dart';
import '../services/session_controller.dart';
import 'history_page.dart';
import 'privacy_page.dart';
import 'strings.dart';
import 'theme.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.controller});

  final SessionController controller;

  @override
  Widget build(BuildContext context) {
    final status = controller.status;
    final pendingCount = controller.pendingCount;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(Strings.homeTitle, style: TextStyle(fontWeight: FontWeight.w700)),
            if (controller.session != null)
              Text(
                controller.session!.workerCode,
                style: const TextStyle(fontSize: 12, color: Brand.muted, fontWeight: FontWeight.w400),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: Strings.history,
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => HistoryPage(controller: controller)),
            ),
          ),
          IconButton(
            tooltip: Strings.privacy,
            icon: const Icon(Icons.lock_outline),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => PrivacyPage(controller: controller)),
            ),
          ),
          IconButton(
            tooltip: Strings.signOut,
            icon: const Icon(Icons.logout),
            onPressed: () => _confirmSignOut(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            if (pendingCount > 0) _PendingBanner(controller: controller, count: pendingCount),
            if (controller.rejected.isNotEmpty) _RejectedBanner(controller: controller),
            _ServerClockCard(controller: controller),
            const SizedBox(height: 16),
            if (status?.worker != null) _WorkerCard(worker: status!.worker!, site: status.site),
            const SizedBox(height: 16),
            if (status != null) _ShiftCard(status: status),
            const SizedBox(height: 24),
            _PunchButtons(controller: controller),
            const SizedBox(height: 16),
            if (controller.notice != null)
              Container(
                key: const Key('notice'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Brand.ivory,
                  border: Border.all(color: Brand.ruleStrong),
                  borderRadius: BorderRadius.circular(Brand.radius),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline, size: 18, color: Brand.blue),
                    const SizedBox(width: 8),
                    Expanded(child: Text(controller.notice!, style: const TextStyle(fontSize: 14))),
                  ],
                ),
              ),
            if (status == null) ...[
              const SizedBox(height: 8),
              Text(
                Strings.serverDown,
                style: const TextStyle(color: Brand.attention, fontSize: 14),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: controller.refresh,
                child: const Text(Strings.pendingRetry),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(Strings.signOut),
        content: Text(
          controller.pendingCount > 0
              ? 'Quedan ${controller.pendingCount} fichajes sin enviar. Si cierras sesión se quedan en el teléfono hasta que vuelvas a entrar.'
              : 'Se borrarán tus datos de acceso de este teléfono.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(Strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(Strings.signOut),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.signOut();
    }
  }
}

class _PendingBanner extends StatelessWidget {
  const _PendingBanner({required this.controller, required this.count});

  final SessionController controller;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('pending-banner'),
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E8),
        border: Border.all(color: Brand.attention),
        borderRadius: BorderRadius.circular(Brand.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.cloud_off_outlined, size: 18, color: Brand.attention),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$count ${count == 1 ? 'fichaje guardado' : 'fichajes guardados'} en el teléfono',
                  style: const TextStyle(fontWeight: FontWeight.w600, color: Brand.attention),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Se enviarán solos al volver la conexión. La hora que cuenta la pone el servidor.',
            style: TextStyle(fontSize: 13, color: Brand.attention),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            key: const Key('retry-queue'),
            onPressed: controller.syncing ? null : controller.syncNow,
            child: Text(controller.syncing ? Strings.retrying : Strings.pendingRetry),
          ),
        ],
      ),
    );
  }
}

class _RejectedBanner extends StatelessWidget {
  const _RejectedBanner({required this.controller});

  final SessionController controller;

  @override
  Widget build(BuildContext context) {
    final rejected = controller.rejected;
    return Container(
      key: const Key('rejected-banner'),
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4F2),
        border: Border.all(color: Brand.danger),
        borderRadius: BorderRadius.circular(Brand.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Un fichaje fue rechazado por el servidor',
            style: TextStyle(fontWeight: FontWeight.w600, color: Brand.danger),
          ),
          const SizedBox(height: 6),
          for (final item in rejected)
            Text(
              '${item.label}: ${serverErrorText(item.rejectionCode ?? 'desconocido')}',
              style: const TextStyle(fontSize: 13, color: Brand.danger),
            ),
        ],
      ),
    );
  }
}

class _ServerClockCard extends StatelessWidget {
  const _ServerClockCard({required this.controller});

  final SessionController controller;

  @override
  Widget build(BuildContext context) {
    final server = controller.estimatedServerNow;
    final device = DateTime.now();
    final formatter = DateFormat('HH:mm:ss', 'es_MX');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Brand.ink,
        borderRadius: BorderRadius.circular(Brand.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            Strings.serverTime.toUpperCase(),
            style: const TextStyle(color: Color(0xFFBFBCB4), fontSize: 11, letterSpacing: 1.2),
          ),
          const SizedBox(height: 4),
          Text(
            server == null ? '—:—:—' : formatter.format(server.toLocal()),
            key: const Key('server-clock'),
            style: const TextStyle(color: Brand.ivory, fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -0.5),
          ),
          const SizedBox(height: 6),
          Text(
            '${Strings.deviceTime}: ${formatter.format(device)} · '
            '${controller.status?.zone ?? 'America/Mexico_City'}',
            style: const TextStyle(color: Color(0xFFBFBCB4), fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _WorkerCard extends StatelessWidget {
  const _WorkerCard({required this.worker, required this.site});

  final Worker worker;
  final Site? site;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: Brand.blue,
          child: Text(
            worker.initials,
            style: const TextStyle(color: Brand.ivory, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(worker.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              if (site != null)
                Text(site!.name, style: const TextStyle(fontSize: 13, color: Brand.muted)),
            ],
          ),
        ),
      ],
    );
  }
}

class _ShiftCard extends StatelessWidget {
  const _ShiftCard({required this.status});

  final ServerStatus status;

  @override
  Widget build(BuildContext context) {
    final shift = status.shift;
    final last = status.lastPunch;
    final minutes = shift == null ? 0 : shift.workedSeconds ~/ 60;
    final hours = minutes ~/ 60;
    final rest = minutes % 60;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Brand.ivory,
        border: Border.all(color: Brand.rule),
        borderRadius: BorderRadius.circular(Brand.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            shift == null ? Strings.noOpenShift : Strings.openShift,
            style: const TextStyle(fontSize: 12, color: Brand.muted, letterSpacing: 0.6),
          ),
          const SizedBox(height: 4),
          Text(
            shift == null ? '—' : '${hours}h ${rest.toString().padLeft(2, '0')}m',
            key: const Key('worked-time'),
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
          ),
          if (last != null) ...[
            const SizedBox(height: 10),
            Divider(color: Brand.rule),
            const SizedBox(height: 10),
            Text(
              '${Strings.lastPunch}: ${last.label} · ${_time(last.serverUtc)}',
              key: const Key('last-punch'),
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 2),
            Text(
              last.seal.isSealed ? Strings.sealDone : Strings.sealQueued,
              style: TextStyle(fontSize: 12, color: last.seal.isSealed ? Brand.ok : Brand.attention),
            ),
          ],
        ],
      ),
    );
  }

  static String _time(DateTime? utc) =>
      utc == null ? '—' : DateFormat('HH:mm:ss', 'es_MX').format(utc.toLocal());
}

class _PunchButtons extends StatelessWidget {
  const _PunchButtons({required this.controller});

  final SessionController controller;

  @override
  Widget build(BuildContext context) {
    final status = controller.status;
    final actions = status?.actions;
    final primary = actions?.primary;
    final secondary = actions?.secondary ?? const <PunchAction>[];

    if (primary == null) {
      return OutlinedButton(
        onPressed: controller.refresh,
        child: const Text(Strings.serverDown),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          key: Key('punch-${primary.kind}'),
          onPressed: () => _confirmAndPunch(context, primary),
          child: Text(primary.label),
        ),
        const SizedBox(height: 6),
        Text(
          primary.detail,
          style: const TextStyle(fontSize: 12, color: Brand.muted),
        ),
        for (final action in secondary) ...[
          const SizedBox(height: 10),
          OutlinedButton(
            key: Key('punch-${action.kind}'),
            onPressed: () => _confirmAndPunch(context, action),
            child: Text(action.label),
          ),
        ],
      ],
    );
  }

  /// Dos toques: el botón y esta confirmación. El segundo toque es el que
  /// encola el fichaje, y una sola vez (el servicio corta el doble toque).
  Future<void> _confirmAndPunch(BuildContext context, PunchAction action) async {
    if (controller.api?.lastServerTime == null) {
      // Nunca se ficha a ciegas sobre un servidor que no ha contestado.
      final proceed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text(Strings.noNetworkNotice),
          content: const Text(
            'No hay conexión con el servidor. El fichaje se guarda en el teléfono y se envía al volver la red.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(Strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(Strings.recordWithoutNetwork),
            ),
          ],
        ),
      );
      if (proceed != true || !context.mounted) return;
    } else {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(action.label),
          content: Text(
            '${action.detail}\n\nVas a fichar ${action.what} con la hora del servidor.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(Strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(Strings.confirm),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }

    final result = await controller.punch(action);
    if (!context.mounted) return;
    if (result.busy) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ya se está fichando, espera un momento.')),
      );
    }
  }
}

/// Fichajes rechazados, a la vista mientras dure la sesión.
List<QueuedPunch> rejectedOf(SessionController controller) => controller.rejected;
