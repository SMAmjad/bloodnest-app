import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../models/blood_request.dart';
import '../../models/enums.dart';

/// "A+ blood, 2 units • Just now   [Pending]" row used on the dashboards.
class MyRequestTile extends StatelessWidget {
  const MyRequestTile(this.request, {super.key});
  final BloodRequest request;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: AppCard(
      onTap: () => context.push('/request/${request.id}'),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text:
                        '${request.bloodGroup.label} blood, '
                        '${Fmt.units(request.units)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(
                    text: ' • ${Fmt.timeAgo(request.createdAt)}',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
              style: const TextStyle(fontSize: 15),
            ),
          ),
          const SizedBox(width: 8),
          StatusChip(request.status),
        ],
      ),
    ),
  );
}

/// Nearby request row shown to donors and hospitals.
class NearbyRequestTile extends StatelessWidget {
  const NearbyRequestTile({
    super.key,
    required this.request,
    required this.distanceKm,
    this.highlight = false,
  });
  final BloodRequest request;
  final double distanceKm;

  /// The viewer already offered to help.
  final bool highlight;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: AppCard(
      onTap: () => context.push('/request/${request.id}'),
      child: Row(
        children: [
          BloodGroupBadge(request.bloodGroup, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${Fmt.units(request.units)} needed',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${Fmt.km(distanceKm)} • ${Fmt.timeAgo(request.createdAt)}',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                if (request.address.isNotEmpty)
                  Text(
                    request.address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (request.urgency == Urgency.high)
                const Pill(
                  label: 'Urgent',
                  foreground: AppColors.primaryDark,
                  background: AppColors.primarySoft,
                ),
              if (highlight) ...[
                const SizedBox(height: 4),
                const Pill(
                  label: 'You offered',
                  foreground: AppColors.success,
                  background: AppColors.successSoft,
                ),
              ],
            ],
          ),
        ],
      ),
    ),
  );
}
