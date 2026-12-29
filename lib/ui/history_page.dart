/// Historial del trabajador: las mismas marcas que ve en la web, con su hora
/// del servidor, su origen y si ya tiene constancia de tiempo.
library;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/server_status.dart';
import '../services/session_controller.dart';
import 'strings.dart';
import 'theme.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key, required this.controller});

  final SessionController controller;

  @override
  Widget build(BuildContext context) {
    final marks = controller.status?.period ?? const <PunchMark>[];

    return Scaffold(
      appBar: AppBar(title: const Text(Strings.historyTitle)),
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: marks.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  SizedBox(height: 80),
                  Text(
                    Strings.historyEmpty,
                    key: Key('history-empty'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Brand.muted),
                  ),
                ],
              )
            : ListView.separated(
                key: const Key('history-list'),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                itemCount: marks.length,
                separatorBuilder: (_, _) => const Divider(color: Brand.rule),
                itemBuilder: (context, index) => _MarkRow(mark: marks[index]),
              ),
      ),
    );
  }
}

class _MarkRow extends StatelessWidget {
  const _MarkRow({required this.mark});

  final PunchMark mark;

  @override
  Widget build(BuildContext context) {
    final day = mark.serverUtc == null
        ? '—'
        : DateFormat('EEE d MMM', 'es_MX').format(mark.serverUtc!.toLocal());
    final time = mark.serverUtc == null
        ? '—'
        : DateFormat('HH:mm:ss', 'es_MX').format(mark.serverUtc!.toLocal());

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(time, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                Text(day, style: const TextStyle(fontSize: 11, color: Brand.muted)),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(mark.label, style: const TextStyle(fontSize: 15)),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _Tag(
                      text: mark.origin,
                      color: Brand.muted,
                    ),
                    if (mark.alternative) _Tag(text: Strings.alternative, color: Brand.attention),
                    if (mark.isCorrection) _Tag(text: Strings.correction, color: Brand.attention),
                    _Tag(
                      text: mark.seal.isSealed ? Strings.sealDone : Strings.sealQueued,
                      color: mark.seal.isSealed ? Brand.ok : Brand.attention,
                    ),
                  ],
                ),
                if (mark.correctionReason != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${mark.correctedBy ?? '—'}: ${mark.correctionReason!}',
                    style: const TextStyle(fontSize: 12, color: Brand.muted),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: color.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(Brand.radius),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, color: color)),
    );
  }
}
