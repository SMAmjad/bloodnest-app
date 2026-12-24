import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../../models/blood_group.dart';
import '../../models/enums.dart';
import '../../models/user_profile.dart';
import '../../providers/providers.dart';
import '../location/location_field.dart';
import '../location/location_picker_screen.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final UserProfile _original;
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _hospital;
  BloodGroup? _group;
  Gender? _gender;
  PickedLocation? _location;
  bool _locationChanged = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _original = ref.read(currentProfileProvider).value!;
    _name = TextEditingController(text: _original.name);
    _phone = TextEditingController(text: _original.phone);
    _hospital = TextEditingController(text: _original.hospitalName ?? '');
    _group = _original.bloodGroup;
    _gender = _original.gender;
    if (_original.location != null) {
      _location = PickedLocation(_original.location!, _original.address);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _hospital.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final repo = ref.read(profileRepositoryProvider);
    final p = _original;
    try {
      await repo.update(
        p.uid,
        name: _name.text,
        phone: _phone.text,
        bloodGroup: p.isHospital ? null : _group,
        gender: p.isHospital ? null : _gender,
        hospitalName: p.isHospital ? _hospital.text : null,
      );
      if (_locationChanged && _location != null) {
        await repo.updateLocation(
          p.uid,
          p.role,
          _location!.point,
          address: _location!.address,
        );
      }
      if (!mounted) return;
      context.showSnack('Profile updated');
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) context.showSnack('Couldn\'t save. Try again.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    final isHospital = _original.isHospital;
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              validator: (v) => Validators.required(v, 'Name'),
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            gap,
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              validator: Validators.phone,
              decoration: const InputDecoration(labelText: 'Phone'),
            ),
            if (isHospital) ...[
              gap,
              TextFormField(
                controller: _hospital,
                validator: (v) => Validators.required(v, 'Hospital name'),
                decoration: const InputDecoration(labelText: 'Hospital Name'),
              ),
            ] else ...[
              gap,
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<BloodGroup>(
                      initialValue: _group,
                      decoration: const InputDecoration(
                        labelText: 'Blood Group',
                      ),
                      items: [
                        for (final g in BloodGroup.values)
                          DropdownMenuItem(value: g, child: Text(g.label)),
                      ],
                      onChanged: (g) => setState(() => _group = g),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<Gender>(
                      initialValue: _gender,
                      decoration: const InputDecoration(labelText: 'Gender'),
                      items: [
                        for (final g in Gender.values)
                          DropdownMenuItem(value: g, child: Text(g.label)),
                      ],
                      onChanged: (g) => setState(() => _gender = g),
                    ),
                  ),
                ],
              ),
            ],
            gap,
            const Text(
              'Location',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            LocationField(
              value: _location,
              onChanged: (l) => setState(() {
                _location = l;
                _locationChanged = true;
              }),
            ),
            const SizedBox(height: 28),
            LoadingButton(
              label: 'Save changes',
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
