import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../models/enums.dart';
import '../../models/user_profile.dart';
import '../../providers/providers.dart';
import '../donor/donor_dashboard.dart';
import '../hospital/hospital_dashboard.dart';
import '../patient/patient_dashboard.dart';

/// Picks the dashboard for the signed-in user's role.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider).value;
    if (profile == null) return const Scaffold(body: LoadingView());

    return Scaffold(
      appBar: const BrandAppBar(),
      body: switch (profile.role) {
        UserRole.patient => PatientDashboard(profile: profile),
        UserRole.donor => DonorDashboard(profile: profile),
        UserRole.hospital => HospitalDashboard(profile: profile),
      },
    );
  }
}

/// Banner asking donors / hospitals to set a location so they can be matched.
class MissingLocationBanner extends StatelessWidget {
  const MissingLocationBanner({super.key, required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    if (profile.location != null || profile.isPatient) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          leading: const Icon(
            Icons.location_off_outlined,
            color: AppColors.warning,
          ),
          title: const Text(
            'Set your location',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: const Text(
            'People nearby can\'t find you until you add a location.',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/edit-profile'),
        ),
      ),
    );
  }
}
