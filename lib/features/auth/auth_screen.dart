import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../../data/auth_repository.dart';
import '../../models/blood_group.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';
import '../legal/legal_screen.dart';
import '../location/location_field.dart';
import '../location/location_picker_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _signUp = false;

  void _switch(bool signUp) => setState(() => _signUp = signUp);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                children: [
                  const AppLogo(height: 72),
                  const SizedBox(height: 20),
                  Text(
                    'Login or create an account\nto find and donate blood',
                    textAlign: TextAlign.center,
                    style: context.text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _TabLabel('Login', !_signUp, () => _switch(false)),
                      const SizedBox(width: 32),
                      _TabLabel('Sign Up', _signUp, () => _switch(true)),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _SocialButtons(signUp: _signUp),
                  const SizedBox(height: 20),
                  _OrDivider(
                    label: _signUp
                        ? 'or sign up with email'
                        : 'or log in with email',
                  ),
                  const SizedBox(height: 20),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _signUp
                        ? _SignUpForm(onLogin: () => _switch(false))
                        : _LoginForm(onSignUp: () => _switch(true)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabLabel extends StatelessWidget {
  const _TabLabel(this.label, this.selected, this.onTap);
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 2.5,
            width: selected ? 90 : 0,
            color: AppColors.primary,
          ),
        ],
      ),
    ),
  );
}

class _PasswordField extends StatefulWidget {
  const _PasswordField({
    required this.controller,
    this.validator,
    this.action = TextInputAction.done,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final TextInputAction action;
  final VoidCallback? onSubmitted;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    obscureText: _hidden,
    textInputAction: widget.action,
    autofillHints: const [AutofillHints.password],
    onFieldSubmitted: (_) => widget.onSubmitted?.call(),
    validator: widget.validator,
    decoration: InputDecoration(
      hintText: 'Password',
      suffixIcon: IconButton(
        icon: Icon(_hidden ? Icons.visibility_off : Icons.visibility, size: 20),
        onPressed: () => setState(() => _hidden = !_hidden),
      ),
    ),
  );
}

// ------------------------------------------------------------------- login --

class _LoginForm extends ConsumerStatefulWidget {
  const _LoginForm({required this.onSignUp});
  final VoidCallback onSignUp;

  @override
  ConsumerState<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends ConsumerState<_LoginForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    final auth = ref.read(authRepositoryProvider);
    try {
      // Accounts without a profile are sent to "Complete your profile".
      await auth.signIn(_email.text, _password.text);
    } catch (e) {
      if (mounted) context.showSnack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final controller = TextEditingController(text: _email.text);
    final email = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset password'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(hintText: 'Your email'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Send link'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (email == null || Validators.email(email) != null) return;
    try {
      await ref.read(authRepositoryProvider).sendPasswordReset(email);
      if (mounted) context.showSnack('Password reset link sent to $email');
    } catch (e) {
      if (mounted) context.showSnack(e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              validator: Validators.email,
              decoration: const InputDecoration(hintText: 'Email'),
            ),
            const SizedBox(height: 12),
            _PasswordField(
              controller: _password,
              validator: (v) => Validators.required(v, 'Password'),
              onSubmitted: _submit,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _forgotPassword,
                child: const Text('Forgot password?'),
              ),
            ),
            const SizedBox(height: 8),
            LoadingButton(
              label: 'Log in',
              loading: _loading,
              color: AppColors.primaryDark,
              onPressed: _submit,
            ),
            const SizedBox(height: 12),
            _SwitchPrompt(
              text: 'Don\'t have an account?',
              action: 'Sign Up',
              onTap: widget.onSignUp,
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- sign up --

class _SignUpForm extends ConsumerStatefulWidget {
  const _SignUpForm({required this.onLogin});
  final VoidCallback onLogin;

  @override
  ConsumerState<_SignUpForm> createState() => _SignUpFormState();
}

class _SignUpFormState extends ConsumerState<_SignUpForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  final _hospital = TextEditingController();
  UserRole? _role;
  BloodGroup? _group;
  Gender? _gender;
  PickedLocation? _location;
  bool _locationError = false;
  bool _loading = false;

  bool get _isHospital => _role == UserRole.hospital;
  bool get _needsLocation => _role == UserRole.donor || _isHospital;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _phone, _hospital]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final valid = _form.currentState!.validate();
    setState(() => _locationError = _needsLocation && _location == null);
    if (!valid || _locationError) return;
    FocusScope.of(context).unfocus();

    setState(() => _loading = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .signUp(
            SignUpData(
              name: _name.text,
              email: _email.text,
              password: _password.text,
              phone: _phone.text,
              role: _role!,
              address: _location?.address ?? '',
              location: _location?.point,
              bloodGroup: _isHospital ? null : _group,
              gender: _isHospital ? null : _gender,
              hospitalName: _isHospital ? _hospital.text : null,
            ),
          );
      // The router moves to the dashboard once the profile exists.
    } catch (e) {
      if (mounted) context.showSnack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    return Form(
      key: _form,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              validator: (v) => Validators.required(v, 'Name'),
              decoration: const InputDecoration(hintText: 'Name'),
            ),
            gap,
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              validator: Validators.email,
              decoration: const InputDecoration(hintText: 'Email'),
            ),
            gap,
            _PasswordField(
              controller: _password,
              action: TextInputAction.next,
              validator: Validators.password,
            ),
            gap,
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.telephoneNumber],
              validator: Validators.phone,
              decoration: const InputDecoration(
                hintText: 'Phone (e.g. 0300 1234567)',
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
                decoration: const InputDecoration(hintText: 'Hospital Name'),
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
            if (_role == UserRole.donor)
              const Padding(
                padding: EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  'Only your approximate area is shown to others — never your exact address.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            const SizedBox(height: 20),
            LoadingButton(
              label: 'Sign Up',
              loading: _loading,
              onPressed: _submit,
            ),
            const SizedBox(height: 10),
            const LegalConsentText(),
            const SizedBox(height: 12),
            _SwitchPrompt(
              text: 'Already have an account?',
              action: 'Log in',
              onTap: widget.onLogin,
            ),
          ],
        ),
      ),
    );
  }
}

/// "Continue with Google" / "Continue with Apple". The same buttons log in
/// existing users and sign up new ones (who then complete their profile).
class _SocialButtons extends ConsumerStatefulWidget {
  const _SocialButtons({required this.signUp});
  final bool signUp;

  @override
  ConsumerState<_SocialButtons> createState() => _SocialButtonsState();
}

class _SocialButtonsState extends ConsumerState<_SocialButtons> {
  SocialProvider? _busy;

  Future<void> _go(SocialProvider provider) async {
    setState(() => _busy = provider);
    try {
      await ref.read(authRepositoryProvider).signInWith(provider);
    } catch (e) {
      if (mounted) context.showSnack(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final verb = widget.signUp ? 'Sign up' : 'Continue';
    Widget spinner(Color c) => SizedBox.square(
      dimension: 20,
      child: CircularProgressIndicator(strokeWidth: 2.2, color: c),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            foregroundColor: AppColors.textPrimary,
            side: const BorderSide(color: AppColors.border, width: 1.4),
          ),
          onPressed: _busy == null ? () => _go(SocialProvider.google) : null,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_busy == SocialProvider.google)
                spinner(AppColors.textSecondary)
              else
                Image.asset('assets/images/google_g.png', height: 20),
              const SizedBox(width: 12),
              Text('$verb with Google'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),
          ),
          onPressed: _busy == null ? () => _go(SocialProvider.apple) : null,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_busy == SocialProvider.apple)
                spinner(Colors.white)
              else
                const Icon(Icons.apple, size: 24),
              const SizedBox(width: 10),
              Text('$verb with Apple'),
            ],
          ),
        ),
      ],
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(child: Divider()),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
      ),
      const Expanded(child: Divider()),
    ],
  );
}

class _SwitchPrompt extends StatelessWidget {
  const _SwitchPrompt({
    required this.text,
    required this.action,
    required this.onTap,
  });
  final String text;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Text(text),
      TextButton(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          minimumSize: Size.zero,
        ),
        onPressed: onTap,
        child: Text(action),
      ),
    ],
  );
}
