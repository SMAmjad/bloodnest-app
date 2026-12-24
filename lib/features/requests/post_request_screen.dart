import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../models/blood_group.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';
import '../location/location_field.dart';
import '../location/location_picker_screen.dart';

class PostRequestScreen extends ConsumerStatefulWidget {
  const PostRequestScreen({super.key});

  @override
  ConsumerState<PostRequestScreen> createState() => _PostRequestScreenState();
}

class _PostRequestScreenState extends ConsumerState<PostRequestScreen> {
  final _form = GlobalKey<FormState>();
  final _units = TextEditingController(text: '1');
  final _message = TextEditingController();
  BloodGroup? _group;
  Urgency _urgency = Urgency.high;
  PickedLocation? _location;
  bool _locationError = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // Default to the patient's own blood group.
    _group = ref.read(currentProfileProvider).value?.bloodGroup;
  }

  @override
  void dispose() {
    _units.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final valid = _form.currentState!.validate();
    setState(() => _locationError = _location == null);
    if (!valid || _locationError) return;
    final profile = ref.read(currentProfileProvider).value;
    if (profile == null) return;

    setState(() => _saving = true);
    try {
      final id = await ref
          .read(requestRepositoryProvider)
          .create(
            patient: profile,
            bloodGroup: _group!,
            units: int.parse(_units.text),
            urgency: _urgency,
            location: _location!.point,
            address: _location!.address,
            message: _message.text,
          );
      if (!mounted) return;
      context.showSnack('Request posted. Alerting donors nearby…');
      context.pushReplacement('/request/$id');
    } catch (_) {
      if (mounted) {
        context.showSnack(
          'Couldn\'t post the request. Try again.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(fontWeight: FontWeight.w600, fontSize: 15);
    const gap = SizedBox(height: 18);

    return Scaffold(
      appBar: AppBar(title: const Text('Post Blood Request')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            const Text('Blood Group', style: label),
            const SizedBox(height: 8),
            DropdownButtonFormField<BloodGroup>(
              initialValue: _group,
              hint: const Text('Select blood group'),
              validator: (v) =>
                  v == null ? 'Please select a blood group' : null,
              items: [
                for (final g in BloodGroup.values)
                  DropdownMenuItem(value: g, child: Text(g.label)),
              ],
              onChanged: (g) => setState(() => _group = g),
            ),
            gap,
            const Text('Units Needed', style: label),
            const SizedBox(height: 8),
            TextFormField(
              controller: _units,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(2),
              ],
              validator: (v) {
                final n = int.tryParse(v ?? '');
                if (n == null || n < 1) return 'Enter at least 1 unit';
                if (n > AppConstants.maxUnitsPerRequest) {
                  return 'Max ${AppConstants.maxUnitsPerRequest} units per request';
                }
                return null;
              },
            ),
            gap,
            const Text('Urgency', style: label),
            const SizedBox(height: 4),
            RadioGroup<Urgency>(
              groupValue: _urgency,
              onChanged: (u) => setState(() => _urgency = u ?? _urgency),
              child: Row(
                children: [
                  for (final u in Urgency.values)
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _urgency = u),
                        child: Row(
                          children: [
                            Radio<Urgency>(value: u),
                            Flexible(child: Text(u.label)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            gap,
            const Text('Location', style: label),
            const SizedBox(height: 8),
            LocationField(
              value: _location,
              autoDetect: true,
              hint: 'Where is the blood needed?',
              errorText: _locationError ? 'Please set the location' : null,
              onChanged: (l) => setState(() {
                _location = l;
                _locationError = false;
              }),
            ),
            gap,
            const Text.rich(
              TextSpan(
                text: 'Message ',
                style: label,
                children: [
                  TextSpan(
                    text: '(Optional)',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _message,
              maxLines: 4,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Hospital name, ward, patient condition…',
              ),
            ),
            const SizedBox(height: 12),
            LoadingButton(
              label: 'SUBMIT',
              loading: _saving,
              color: AppColors.secondary,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
