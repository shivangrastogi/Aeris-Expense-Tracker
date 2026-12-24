import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme.dart';
import '../providers/auth_provider.dart';
import '../providers/transactions_provider.dart';
import '../services/sms_import_service.dart';
import '../services/sms_service.dart';
import 'aeris_toast.dart';
import 'ds.dart';
import 'sms_disclosure.dart';

/// "Import older bank messages": pick how far back, then scan. Lives on the Me
/// tab (and Settings) so people can find it without digging.
Future<void> showImportPastSmsSheet(BuildContext context) =>
    showDsSheet<void>(context,
        title: 'Import older bank messages',
        builder: (_) => const _ImportPastSms());

const _backfillKey = 'backfill_days';
const _choices = [(30, '1 month'), (90, '3 months'), (180, '6 months'), (365, '1 year')];

class _ImportPastSms extends ConsumerStatefulWidget {
  const _ImportPastSms();
  @override
  ConsumerState<_ImportPastSms> createState() => _ImportPastSmsState();
}

class _ImportPastSmsState extends ConsumerState<_ImportPastSms> {
  int _days = 90;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final d = p.getInt(_backfillKey);
      if (d != null && mounted) setState(() => _days = d);
    });
  }

  String get _label => _choices.where((c) => c.$1 == _days).firstOrNull?.$2 ??
      '$_days days';

  Future<void> _scan() async {
    final uid = ref.read(currentUserIdProvider);
    if (uid == null) return;
    final messenger = ScaffoldMessenger.of(context);
    if (!await SmsService.instance.hasPermission()) {
      if (!mounted) return;
      final ok = await requestSmsWithDisclosure(context);
      if (!ok) return;
    }
    setState(() => _busy = true);
    await (await SharedPreferences.getInstance()).setInt(_backfillKey, _days);
    final progress = ref.read(importProgressProvider.notifier);
    final blocked = ref.read(blockedSendersProvider).valueOrNull ?? const {};
    try {
      final n = await SmsImportService.instance.backfill(
        uid,
        blocked: blocked,
        days: _days,
        onProgress: (d, t) => progress.state = d >= t ? null : (done: d, total: t),
      );
      messenger.showToast(SnackBar(
          content: Text(n > 0
              ? 'Added $n transactions from the last $_label.'
              : 'Nothing new found in the last $_label.')));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      messenger.showToast(SnackBar(content: Text("Couldn't import: $e")));
    } finally {
      progress.state = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
            'New bank alerts are added on their own. Use this once to bring in '
            'past ones. Messages are read on your phone and not uploaded.',
            style: Ts.bodyS.copyWith(color: tk.t2)),
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (d, label) in _choices)
            ChoiceChip(
              label: Text(label),
              selected: _days == d,
              onSelected: _busy ? null : (_) => setState(() => _days = d),
            ),
        ]),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _busy ? null : _scan,
            child: _busy
                ? RisingLoader(color: tk.onAcc)
                : Text('Import last $_label'),
          ),
        ),
      ],
    );
  }
}
