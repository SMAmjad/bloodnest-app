import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../models/blood_group.dart';
import '../../providers/providers.dart';

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  late final Map<BloodGroup, TextEditingController> _controllers;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final inventory = ref.read(currentProfileProvider).value?.inventory ?? {};
    _controllers = {
      for (final g in BloodGroup.values)
        g: TextEditingController(text: '${inventory[g] ?? 0}'),
    };
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _bump(BloodGroup g, int delta) {
    final c = _controllers[g]!;
    final next = ((int.tryParse(c.text) ?? 0) + delta).clamp(0, 9999);
    setState(() => c.text = '$next');
  }

  Future<void> _save() async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(profileRepositoryProvider).updateInventory(uid, {
        for (final e in _controllers.entries)
          e.key: (int.tryParse(e.value.text) ?? 0).clamp(0, 9999),
      });
      if (!mounted) return;
      context.showSnack('Inventory updated');
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) context.showSnack('Couldn\'t save. Try again.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Update Blood Inventory')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Text(
            'Keep stock up to date so patients nearby are matched with your '
            'hospital when you can help.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          for (final g in BloodGroup.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    BloodGroupBadge(g, size: 42),
                    const SizedBox(width: 12),
                    const Expanded(child: Text('Units')),
                    IconButton.outlined(
                      onPressed: () => _bump(g, -1),
                      icon: const Icon(Icons.remove, size: 18),
                    ),
                    SizedBox(
                      width: 64,
                      child: TextField(
                        controller: _controllers[g],
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(4),
                        ],
                      ),
                    ),
                    IconButton.outlined(
                      onPressed: () => _bump(g, 1),
                      icon: const Icon(Icons.add, size: 18),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          LoadingButton(
            label: 'Save Inventory',
            loading: _saving,
            color: AppColors.secondary,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
