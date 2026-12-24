import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../../data/auth_repository.dart';
import '../../models/blood_group.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';
import '../../providers/session.dart';
import '../legal/legal_screen.dart';
import '../location/location_field.dart';
import '../location/location_picker_screen.dart';

/// Shown after the first Google / Apple sign-in (or for any signed-in account
/// that has no profile yet). Name and photo come from the provider.
class CompleteProfileScreen extends ConsumerStatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  ConsumerState<CompleteProfileScreen> createState() =>
      _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends ConsumerState<CompleteProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  final _phone = TextEditingController();
  final _hospital = TextEditingController();
  UserRole? _role;
  BloodGroup? _group;
  Gender? _gender;
  PickedLocation? _location;
  bool _locationError = false;
  bool _saving = false;

  bool get _isHospital => _role == UserRole.hospital;
  bool get _needsLocation => _role == UserRole.donor || _isHospital;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authRepositoryProvider).currentUser;
    _name = TextEditingController(text: user?.displayName ?? '');
    _phone.text = user?.phoneNumber ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _hospital.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final valid = _form.currentState!.validate();
    setState(() => _locationError = _needsLocation && _location == null);
    if (!valid || _locationError) return;
    FocusScope.of(context).unfocus();

    final user = ref.read(authRepositoryProvider).currentUser;
    setState(() => _saving = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .completeProfile(
            SignUpData(
              name: _name.text,
              phone: _phone.text,
              role: _role!,
              address: _location?.address ?? '',
              location: _location?.point,
              bloodGroup: _isHospital ? null : _group,
              gender: _isHospital ? null : _gender,
              hospitalName: _isHospital ? _hospital.text : null,
              photoUrl: user?.photoURL,
            ),
          );
      // The router opens the dashboard once the profile exists.
    } catch (e) {
      if (mounted) context.showSnack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authRepositoryProvider).currentUser;
    const gap = SizedBox(height: 12);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Complete your profile'),
        actions: [
          TextButton(
            onPressed: () => signOutUser(ref),
            child: const Text('Cancel'),
          ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: [
            Center(
              child: InitialsAvatar(
                initials: _initials(_name.text),
                radius: 44,
                photoUrl: user?.photoURL,
              ),
            ),
            const SizedBox(height: 10),
            if (user?.email != null)
              Text(
                user!.email!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            const SizedBox(height: 6),
            const Text(
              'A few details so we can match you with people nearby.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              validator: (v) => Validators.required(v, 'Name'),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            gap,
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              validator: Validators.phone,
              decoration: const InputDecoration(
                labelText: 'Phone (e.g. 0300 1234567)',
              ),
            ),
            gap,
            DropdownButtonFormField<UserRole>(
              initialValue: _role,
              hint: const Text('Select Role'),
              validator: (v) => v == null ? 'Please select a role' : null,
              items: [
                for (final r in UserRole.values)
                  DropdownMenuItem(value: r, child: Text(r.label)),
              ],
              onChanged: (r) => setState(() => _role = r),
            ),
            if (!_isHospital) ...[
              gap,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: DropdownButtonFormField<BloodGroup>(
                      initialValue: _group,
                      hint: const Text('Blood Group'),
                      validator: (v) => v == null ? 'Required' : null,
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
                      hint: const Text('Gender'),
                      validator: (v) => v == null ? 'Required' : null,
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
            if (_isHospital) ...[
              gap,
              TextFormField(
                controller: _hospital,
                textCapitalization: TextCapitalization.words,
                validator: (v) => Validators.required(v, 'Hospital name'),
                decoration: const InputDecoration(labelText: 'Hospital Name'),
              ),
            ],
            gap,
            LocationField(
              value: _location,
              hint: _needsLocation
                  ? 'Address (used to match you nearby)'
                  : 'Address (optional)',
              errorText: _locationError ? 'Please set your location' : null,
              onChanged: (l) => setState(() {
                _location = l;
                _locationError = false;
              }),
            ),
            const SizedBox(height: 24),
            LoadingButton(
              label: 'Continue',
              loading: _saving,
              onPressed: _submit,
            ),
            const SizedBox(height: 10),
            const LegalConsentText(action: 'continuing'),
          ],
        ),
      ),
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts[1][0] : ''))
        .toUpperCase();
  }
}
