import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/launcher_service.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../models/blood_request.dart';
import '../../models/user_profile.dart';
import '../../providers/providers.dart';

class RequestDetailsScreen extends ConsumerWidget {
  const RequestDetailsScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = ref.watch(requestProvider(id));
    final me = ref.watch(currentProfileProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Request Details')),
      body: AsyncView(
        value: request,
        onRetry: () => ref.invalidate(requestProvider(id)),
        data: (r) {
          if (r == null || me == null) {
            return const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Request not found',
              message: 'It may have been removed.',
            );
          }
          return _Details(request: r, me: me);
        },
      ),
    );
  }
}

class _Details extends ConsumerStatefulWidget {
  const _Details({required this.request, required this.me});
  final BloodRequest request;
  final UserProfile me;

  @override
  ConsumerState<_Details> createState() => _DetailsState();
}

class _DetailsState extends ConsumerState<_Details> {
  bool _busy = false;

  BloodRequest get r => widget.request;
  UserProfile get me => widget.me;
  bool get _isOwner => r.patientId == me.uid;

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) context.showSnack(success);
    } catch (_) {
      if (mounted) {
        context.showSnack('Something went wrong. Try again.', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final ok = await confirmDialog(
      context,
      title: 'Cancel request?',
      message: 'Donors will no longer see this request.',
      confirmLabel: 'Cancel request',
      destructive: true,
    );
    if (ok) {
      await _run(
        () => ref.read(requestRepositoryProvider).cancel(r.id),
        'Request cancelled',
      );
    }
  }

  Future<void> _complete() async {
    final repo = ref.read(profileRepositoryProvider);
    final List<UserProfile?> responders;
    try {
      responders = await Future.wait(r.responderIds.map(repo.fetch));
    } catch (_) {
      if (mounted) {
        context.showSnack('Check your connection and try again.', error: true);
      }
      return;
    }
    if (!mounted) return;
    final donors = responders.whereType<UserProfile>().toList();
    String? selected;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Mark as completed'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                donors.isEmpty
                    ? 'Glad you got the blood you needed!'
                    : 'Who donated? We\'ll add it to their donation history.',
              ),
              if (donors.isNotEmpty)
                RadioGroup<String?>(
                  groupValue: selected,
                  onChanged: (v) => setLocal(() => selected = v),
                  child: Column(
                    children: [
                      for (final d in donors)
                        RadioListTile<String?>(
                          contentPadding: EdgeInsets.zero,
                          value: d.uid,
                          title: Text(d.displayName),
                          subtitle: Text(d.role.label),
                        ),
                      const RadioListTile<String?>(
                        contentPadding: EdgeInsets.zero,
                        value: null,
                        title: Text('Someone else'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Not yet'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Complete'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await _run(
        () => ref
            .read(requestRepositoryProvider)
            .complete(r.id, donorId: selected),
        'Request completed. Stay healthy!',
      );
    }
  }

  Future<void> _offerHelp() async {
    final ok = await confirmDialog(
      context,
      title: 'Offer to help?',
      message:
          '${r.patientName} will be notified and can contact you on '
          '${me.phone}.',
      confirmLabel: 'Yes, I can help',
    );
    if (ok) {
      await _run(
        () => ref.read(requestRepositoryProvider).respond(r.id, me.uid),
        'Thank you! The patient has been notified.',
      );
    }
  }

  /// Why this user can't offer help (null when they can).
  String? get _cannotHelpReason {
    if (!r.status.isActive) {
      return 'This request is ${r.status.label.toLowerCase()}.';
    }
    if (me.isPatient) return 'Only donors and hospitals can offer help.';
    if (me.isDonor) {
      final g = me.bloodGroup;
      if (g == null || !g.canDonateTo(r.bloodGroup)) {
        return 'Your blood group isn\'t compatible with ${r.bloodGroup.label}.';
      }
      if (!me.isEligibleToDonate) {
        return 'You can donate again from ${Fmt.date(me.nextEligibleDate)}.';
      }
    }
    if (me.isHospital && me.compatibleStockFor(r.bloodGroup) == 0) {
      return 'No compatible units in your inventory.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final distance = me.location == null
        ? null
        : LocationService.distanceKm(me.location!, r.location);
    final responded = r.responderIds.contains(me.uid);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(
          children: [
            _Stat(value: r.bloodGroup.label, label: 'Blood group', big: true),
            _Stat(value: Fmt.units(r.units), label: 'Needed'),
            _Stat(value: Fmt.timeAgo(r.createdAt), label: 'Posted'),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [StatusChip(r.status), UrgencyChip(r.urgency)],
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 200,
            child: GoogleMap(
              liteModeEnabled: true,
              // Static preview so it doesn't fight with page scrolling.
              scrollGesturesEnabled: false,
              zoomGesturesEnabled: false,
              rotateGesturesEnabled: false,
              tiltGesturesEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              initialCameraPosition: CameraPosition(
                target: LatLng(r.location.latitude, r.location.longitude),
                zoom: 14.5,
              ),
              markers: {
                Marker(
                  markerId: const MarkerId('request'),
                  position: LatLng(r.location.latitude, r.location.longitude),
                ),
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_isOwner) ..._ownerActions() else ..._helperActions(responded),
        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 12),
        const SectionTitle('Location'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.location_on_outlined,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                [
                  if (r.address.isNotEmpty) r.address else 'Pinned on map',
                  if (distance != null) Fmt.km(distance),
                ].join(' • '),
              ),
            ),
          ],
        ),
        if (r.message.isNotEmpty) ...[
          const SizedBox(height: 16),
          const SectionTitle('Message'),
          Text(r.message),
        ],
        if (_isOwner && r.responderIds.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionTitle('Offered to help (${r.responderIds.length})'),
          for (final uid in r.responderIds) _ResponderTile(uid: uid),
        ],
      ],
    );
  }

  List<Widget> _ownerActions() => [
    Row(
      children: [
        Expanded(
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.secondary,
              side: const BorderSide(color: AppColors.secondary),
            ),
            onPressed: () => context.push('/request/${r.id}/matches'),
            child: const Text('View Matches'),
          ),
        ),
        if (r.status.isActive) ...[
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              onPressed: _busy ? null : _cancel,
              child: const Text('Cancel Request'),
            ),
          ),
        ],
      ],
    ),
    if (r.status.isActive) ...[
      const SizedBox(height: 10),
      LoadingButton(
        label: 'I received the blood',
        icon: Icons.check_circle_outline,
        color: AppColors.success,
        loading: _busy,
        onPressed: _complete,
      ),
    ],
  ];

  List<Widget> _helperActions(bool responded) {
    final reason = _cannotHelpReason;
    return [
      if (responded)
        const Pill(
          label: 'You offered to help — the patient can contact you',
          foreground: AppColors.success,
          background: AppColors.successSoft,
        )
      else if (reason != null)
        Text(reason, style: const TextStyle(color: AppColors.textSecondary))
      else
        LoadingButton(
          label: 'I can help',
          icon: Icons.volunteer_activism_outlined,
          loading: _busy,
          onPressed: _offerHelp,
        ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => Launcher.call(r.patientPhone),
              icon: const Icon(Icons.call_outlined, size: 18),
              label: const Text('Call'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => Launcher.sms(
                r.patientPhone,
                body:
                    'Hi ${r.patientName}, I saw your ${r.bloodGroup.label} '
                    'blood request on BloodNest and can help.',
              ),
              icon: const Icon(Icons.sms_outlined, size: 18),
              label: const Text('SMS'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => Launcher.directions(
                r.location.latitude,
                r.location.longitude,
              ),
              icon: const Icon(Icons.directions_outlined, size: 18),
              label: const Text('Go'),
            ),
          ),
        ],
      ),
    ];
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.big = false});
  final String value;
  final String label;
  final bool big;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: big ? 30 : 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(label, style: const TextStyle(color: AppColors.textSecondary)),
      ],
    ),
  );
}

class _ResponderTile extends ConsumerWidget {
  const _ResponderTile({required this.uid});
  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(profileByIdProvider(uid)).value;
    if (p == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        onTap: () => context.push('/contact/${p.uid}'),
        child: Row(
          children: [
            InitialsAvatar(
              initials: p.initials,
              radius: 20,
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
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    p.isHospital
                        ? 'Hospital'
                        : 'Donor • ${p.bloodGroup?.label ?? ''}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => Launcher.call(p.phone),
              icon: const Icon(Icons.call, color: AppColors.secondary),
            ),
          ],
        ),
      ),
    );
  }
}
