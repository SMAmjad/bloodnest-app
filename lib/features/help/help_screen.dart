import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/launcher_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _faqs = [
    (
      'What qualifies you to donate?',
      'To donate blood you must be in good health, aged 18–65, weigh at least '
          '50 kg, and meet the medical criteria checked at the donation centre. '
          'You can donate whole blood once every 90 days.',
    ),
    (
      'How does BloodNest Smart Match work?',
      'When a request is posted we look for donors and hospitals within 15 km. '
          'Donors must have a compatible blood group, be marked available and be '
          'eligible (90 days since their last donation). Hospitals must hold '
          'compatible stock. Results are ranked by distance, exact blood group '
          'and whether they already offered to help.',
    ),
    (
      'Who can see my location?',
      'Donors\' locations are rounded to about 100 m before anyone else can '
          'see them, and only the distance is shown in results. Request '
          'locations are exact so donors can reach the patient.',
    ),
    (
      'Why am I not getting alerts?',
      'Make sure notifications are on in Settings, your location is set in '
          'your profile and, for donors, "Available to donate" is switched on.',
    ),
    (
      'Is BloodNest a medical service?',
      'No. BloodNest connects people. Always follow the advice of doctors and '
          'the blood bank about screening and transfusion.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help & FAQ')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const Center(
            child: CircleAvatar(
              radius: 40,
              backgroundColor: AppColors.secondary,
              child: Icon(
                Icons.question_mark_rounded,
                color: Colors.white,
                size: 44,
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (final (q, a) in _faqs)
            Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                initiallyExpanded: q == _faqs.first.$1,
                title: Text(
                  q,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                childrenPadding: const EdgeInsets.only(bottom: 12),
                expandedAlignment: Alignment.centerLeft,
                children: [Text(a)],
              ),
            ),
          const SizedBox(height: 16),
          const SectionTitle('Contact support'),
          InkWell(
            onTap: () => Launcher.email(
              AppConstants.supportEmail,
              subject: 'BloodNest support',
            ),
            child: const Text(
              AppConstants.supportEmail,
              style: TextStyle(color: AppColors.secondary, fontSize: 16),
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: () => context.push('/legal/privacy'),
                child: const Text('Privacy Policy'),
              ),
              TextButton(
                onPressed: () => context.push('/legal/terms'),
                child: const Text('Terms of Use'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
