import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/launcher_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../models/misc_models.dart';
import '../../providers/providers.dart';

class MatchResultsScreen extends ConsumerWidget {
  const MatchResultsScreen({
    super.key,
    required this.requestId,
    this.initialTab = 0,
  });
  final String requestId;
  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Smart Match Results'),
          actions: [
            IconButton(
              tooltip: 'Map view',
              onPressed: () => context.push('/request/$requestId/map'),
              icon: const Icon(Icons.map_outlined),
            ),
            const NotificationBell(),
          ],
          bottom: const TabBar(
            indicatorColor: AppColors.secondary,
            dividerColor: AppColors.border,
            labelColor: AppColors.secondary,
            unselectedLabelColor: AppColors.textSecondary,
            labelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            tabs: [
              Tab(text: 'Donors'),
              Tab(text: 'Hospitals'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _MatchList(
              provider: donorMatchesProvider(requestId),
              emptyTitle: 'No matching donors yet',
              emptyMessage:
                  'No available, eligible donors with a compatible blood group '
                  'within 15 km right now. Nearby donors have been alerted.',
            ),
            _MatchList(
              provider: hospitalMatchesProvider(requestId),
              emptyTitle: 'No hospitals with stock nearby',
              emptyMessage:
                  'No hospital within 15 km currently lists compatible blood.',
            ),
          ],
        ),
      ),
    );
  }
}

class _MatchList extends ConsumerWidget {
  const _MatchList({
    required this.provider,
    required this.emptyTitle,
    required this.emptyMessage,
  });
  final FutureProvider<List<MatchResult>> provider;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matches = ref.watch(provider);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(provider.future),
      child: AsyncView(
        value: matches,
        onRetry: () => ref.invalidate(provider),
        data: (list) => list.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 40),
                  EmptyState(
                    icon: Icons.person_search_outlined,
                    title: emptyTitle,
                    message: emptyMessage,
                  ),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) => MatchCard(match: list[i]),
              ),
      ),
    );
  }
}

class MatchCard extends StatelessWidget {
  const MatchCard({super.key, required this.match});
  final MatchResult match;

  @override
  Widget build(BuildContext context) {
    final p = match.profile;
    final status = match.hasResponded
        ? 'Offered to help'
        : (p.isHospital
              ? '${Fmt.units(match.compatibleUnits)} available'
              : 'Available');

    return AppCard(
      onTap: () => context.push('/contact/${p.uid}', extra: match),
      child: Column(
        children: [
          Row(
            children: [
              InitialsAvatar(
                initials: p.initials,
                hospital: p.isHospital,
                photoUrl: p.photoUrl,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      Fmt.km(match.distanceKm),
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (!p.isHospital && p.bloodGroup != null) ...[
                          Pill(
                            label: p.bloodGroup!.label,
                            foreground: AppColors.textPrimary,
                            background: AppColors.neutralSoft,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            status,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: match.hasResponded
                                  ? AppColors.success
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _MatchScore(score: match.score),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ContactButton(
                  icon: Icons.call,
                  label: 'Call',
                  onTap: () => Launcher.call(p.phone),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ContactButton(
                  icon: Icons.sms_rounded,
                  label: 'SMS',
                  onTap: () => Launcher.sms(
                    p.phone,
                    body:
                        'Hi, I found you on BloodNest. I urgently need blood.',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MatchScore extends StatelessWidget {
  const _MatchScore({required this.score});
  final double score;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        '${score.round()}%',
        style: const TextStyle(
          color: AppColors.secondary,
          fontWeight: FontWeight.w800,
          fontSize: 16,
        ),
      ),
      const Text(
        'match',
        style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
      ),
    ],
  );
}

class _ContactButton extends StatelessWidget {
  const _ContactButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(40),
      foregroundColor: AppColors.secondary,
      side: const BorderSide(color: AppColors.secondary),
    ),
    onPressed: onTap,
    icon: Icon(icon, size: 18),
    label: Text(label),
  );
}
