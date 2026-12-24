import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../providers/providers.dart';

/// Lets a donor log a donation made outside the app (e.g. a blood bank).
class RecordDonationScreen extends ConsumerStatefulWidget {
  const RecordDonationScreen({super.key});

  @override
  ConsumerState<RecordDonationScreen> createState() =>
      _RecordDonationScreenState();
}

class _RecordDonationScreenState extends ConsumerState<RecordDonationScreen> {
  DateTime _date = DateTime.now();
  final _place = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final profile = ref.read(currentProfileProvider).value;
    if (profile == null) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(donationRepositoryProvider)
          .record(
            donorId: profile.uid,
            date: _date,
            currentLastDonation: profile.lastDonationAt,
            place: _place.text,
          );
      if (!mounted) return;
      context.showSnack('Donation recorded. Thank you for saving lives!');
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
      appBar: AppBar(title: const Text('Record Donation')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Date of donation',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: _pickDate,
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
              decoration: const InputDecoration(
                suffixIcon: Icon(Icons.calendar_today_outlined, size: 20),
              ),
              child: Text(Fmt.date(_date)),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Where? (optional)',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _place,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'e.g. Indus Hospital blood bank',
            ),
          ),
          const SizedBox(height: 28),
          LoadingButton(label: 'Save', loading: _saving, onPressed: _save),
        ],
      ),
    );
  }
}
