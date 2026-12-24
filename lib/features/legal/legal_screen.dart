import 'package:flutter/gestures.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/launcher_service.dart';
import '../../core/theme/app_colors.dart';

enum LegalDoc {
  privacy('privacy', 'Privacy Policy'),
  terms('terms', 'Terms of Use');

  const LegalDoc(this.slug, this.title);
  final String slug;
  final String title;

  static LegalDoc fromSlug(String? slug) =>
      values.firstWhere((d) => d.slug == slug, orElse: () => privacy);
}

/// Privacy Policy and Terms of Use. Reachable while signed out (from the
/// sign-up form) and from Settings / Help.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.doc});
  final LegalDoc doc;

  static const lastUpdated = '9 December 2026';

  @override
  Widget build(BuildContext context) {
    final sections = doc == LegalDoc.privacy ? _privacy : _terms;
    return Scaffold(
      appBar: AppBar(title: Text(doc.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            const Text(
              'Last updated: $lastUpdated',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 8),
            for (final (title, body) in sections) ...[
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 6),
              Text(body, style: const TextStyle(height: 1.45)),
            ],
            const SizedBox(height: 24),
            const Text(
              'Contact',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 6),
            InkWell(
              onTap: () => Launcher.email(
                AppConstants.supportEmail,
                subject: 'BloodNest ${doc.title}',
              ),
              child: const Text(
                AppConstants.supportEmail,
                style: TextStyle(color: AppColors.secondary, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _privacy = [
    (
      'What we collect',
      '• Account: name, email address, and your profile photo if you add one. '
          'If you sign in with Google or Apple we receive your name, email and '
          'photo from them.\n'
          '• Profile: phone number, role (patient, donor or hospital), blood '
          'group, gender, and for hospitals the hospital name and blood stock.\n'
          '• Location: the location you set in your profile and the location '
          'of each blood request you post. Location is only read while the app '
          'is open; BloodNest never tracks you in the background.\n'
          '• Activity: requests you post, offers to help, donations recorded, '
          'and the notifications sent to you.\n'
          '• Device: a push notification token so we can send you alerts.',
    ),
    (
      'How we use it',
      'Only to run BloodNest: to find compatible donors and hospitals within '
          '15 km of a request, to send emergency alerts, to show your donation '
          'history and when you can donate again, and to let matched people '
          'contact each other. We do not sell your data and we do not show ads.',
    ),
    (
      'Who can see what',
      '• Other signed-in users can see your public profile: name, photo, role, '
          'blood group, phone number and approximate area.\n'
          '• A donor\'s location is rounded to about 100 m before it is stored '
          'in the public profile, and results show only the distance.\n'
          '• A blood request\'s location is exact, so a donor can reach the '
          'patient.\n'
          '• Your email, notification settings, notifications and donation '
          'history are visible only to you.',
    ),
    (
      'Where it is stored',
      'Data is stored with Google Firebase (Authentication, Cloud Firestore, '
          'Cloud Storage and Cloud Messaging). Maps are provided by Google Maps. '
          'These services process data on our behalf under their own security '
          'and privacy terms.',
    ),
    (
      'Health information',
      'Your blood group and donation dates are health-related. They are used '
          'only for matching and eligibility, and you can change or delete them '
          'at any time.',
    ),
    (
      'Your choices',
      '• Edit your profile, location and photo at any time.\n'
          '• Turn off alerts in Settings, or "Available to donate" on your '
          'profile.\n'
          '• Deny location permission and pick your location on the map '
          'instead.\n'
          '• Delete your account in Settings → Delete account. This removes '
          'your profile, photo, notifications and donation history and cancels '
          'your open requests. It cannot be undone.',
    ),
    (
      'Children',
      'BloodNest is not meant for anyone under 18. Blood donors must be adults.',
    ),
    (
      'Changes',
      'If this policy changes we will update the date above and, for important '
          'changes, tell you in the app.',
    ),
  ];

  static const _terms = [
    (
      'What BloodNest is',
      'BloodNest helps patients, donors and hospitals find each other for blood '
          'donation. It is not a medical service, a blood bank or an emergency '
          'service. In a medical emergency, call your local emergency number '
          '(1122 in Pakistan) or go to the nearest hospital.',
    ),
    (
      'Your account',
      'You must be at least 18 years old. Keep your login safe and give true '
          'details: your real name, phone number and blood group. You are '
          'responsible for what happens under your account.',
    ),
    (
      'Using BloodNest fairly',
      'Do not:\n'
          '• post fake or duplicate requests, or requests for anyone other than '
          'a real patient;\n'
          '• ask for or offer money or anything else in exchange for blood;\n'
          '• harass, spam or mislead other users, or use their contact details '
          'for anything other than the blood request;\n'
          '• try to access other people\'s data or interfere with the service.\n'
          'We may suspend or delete accounts that break these rules.',
    ),
    (
      'Medical safety',
      'Every donation must go through a hospital or licensed blood bank, which '
          'decides who may donate and screens the blood. Matches in BloodNest '
          'are based on what users enter and are not a medical assessment. '
          'Donors should only donate if they feel well and meet the blood '
          'bank\'s criteria.',
    ),
    (
      'No guarantee',
      'We work to keep BloodNest available and accurate, but we cannot promise '
          'that a donor will be found, that users will respond, or that the '
          'service will always be available. BloodNest is provided "as is", '
          'and to the extent the law allows we are not liable for losses from '
          'using it or from the actions of other users.',
    ),
    (
      'Ending your account',
      'You can delete your account at any time in Settings. We may close '
          'accounts that break these terms.',
    ),
    (
      'Changes',
      'We may update these terms. If you keep using BloodNest after a change, '
          'you accept the new terms.',
    ),
  ];
}

/// "By signing up you agree to the Terms of Use and Privacy Policy."
class LegalConsentText extends StatefulWidget {
  const LegalConsentText({super.key, this.action = 'signing up'});
  final String action;

  @override
  State<LegalConsentText> createState() => _LegalConsentTextState();
}

class _LegalConsentTextState extends State<LegalConsentText> {
  late final _terms = TapGestureRecognizer()
    ..onTap = () => context.push('/legal/${LegalDoc.terms.slug}');
  late final _privacy = TapGestureRecognizer()
    ..onTap = () => context.push('/legal/${LegalDoc.privacy.slug}');

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const link = TextStyle(
      color: AppColors.secondary,
      fontWeight: FontWeight.w600,
    );
    return Text.rich(
      TextSpan(
        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        children: [
          TextSpan(text: 'By ${widget.action} you agree to our '),
          TextSpan(text: 'Terms of Use', style: link, recognizer: _terms),
          const TextSpan(text: ' and '),
          TextSpan(text: 'Privacy Policy', style: link, recognizer: _privacy),
          const TextSpan(text: '.'),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}
