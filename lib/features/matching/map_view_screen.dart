import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/launcher_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common.dart';
import '../../models/blood_request.dart';
import '../../models/misc_models.dart';
import '../../providers/providers.dart';

/// Shows the request plus matched donors (red) and hospitals (blue).
class MapViewScreen extends ConsumerStatefulWidget {
  const MapViewScreen({super.key, required this.requestId});
  final String requestId;

  @override
  ConsumerState<MapViewScreen> createState() => _MapViewScreenState();
}

class _MapViewScreenState extends ConsumerState<MapViewScreen> {
  MatchResult? _selected;

  Set<Marker> _markers(
    BloodRequest r,
    List<MatchResult> donors,
    List<MatchResult> hospitals,
  ) {
    Marker forMatch(MatchResult m, double hue) {
      final p = m.profile;
      final loc = p.location!;
      return Marker(
        markerId: MarkerId(p.uid),
        position: LatLng(loc.latitude, loc.longitude),
        icon: BitmapDescriptor.defaultMarkerWithHue(hue),
        infoWindow: InfoWindow(
          title: p.isHospital
              ? p.displayName
              : '${p.displayName} • ${p.bloodGroup?.label ?? ''}',
          snippet: '${Fmt.km(m.distanceKm)} — tap to call',
          onTap: () => Launcher.call(p.phone),
        ),
        onTap: () => setState(() => _selected = m),
      );
    }

    return {
      Marker(
        markerId: const MarkerId('request'),
        position: LatLng(r.location.latitude, r.location.longitude),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet),
        infoWindow: InfoWindow(
          title: 'Blood needed: ${r.bloodGroup.label}',
          snippet: r.address,
        ),
      ),
      for (final m in donors)
        if (m.profile.location != null) forMatch(m, BitmapDescriptor.hueRed),
      for (final m in hospitals)
        if (m.profile.location != null) forMatch(m, BitmapDescriptor.hueAzure),
    };
  }

  @override
  Widget build(BuildContext context) {
    final request = ref.watch(requestProvider(widget.requestId));
    final donors = ref.watch(donorMatchesProvider(widget.requestId));
    final hospitals = ref.watch(hospitalMatchesProvider(widget.requestId));

    return Scaffold(
      appBar: AppBar(title: const Text('MAP VIEW')),
      body: AsyncView(
        value: request,
        data: (r) {
          if (r == null) {
            return const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Request not found',
            );
          }
          final d = donors.value ?? const <MatchResult>[];
          final h = hospitals.value ?? const <MatchResult>[];
          final target =
              _selected ??
              (d.isNotEmpty ? d.first : (h.isNotEmpty ? h.first : null));

          return Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: LatLng(
                          r.location.latitude,
                          r.location.longitude,
                        ),
                        zoom: 12.5,
                      ),
                      markers: _markers(r, d, h),
                      circles: {
                        Circle(
                          circleId: const CircleId('radius'),
                          center: LatLng(
                            r.location.latitude,
                            r.location.longitude,
                          ),
                          radius: 15000,
                          strokeWidth: 1,
                          strokeColor: AppColors.primary.withValues(alpha: 0.4),
                          fillColor: AppColors.primary.withValues(alpha: 0.04),
                        ),
                      },
                      myLocationButtonEnabled: false,
                      zoomControlsEnabled: false,
                    ),
                    if (donors.isLoading || hospitals.isLoading)
                      const Positioned(
                        top: 12,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Chip(label: Text('Finding matches…')),
                        ),
                      ),
                    const Positioned(left: 12, top: 12, child: _Legend()),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      if (target != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: AppCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            onTap: () => context.push(
                              '/contact/${target.profile.uid}',
                              extra: target,
                            ),
                            child: Row(
                              children: [
                                InitialsAvatar(
                                  initials: target.profile.initials,
                                  radius: 20,
                                  hospital: target.profile.isHospital,
                                  photoUrl: target.profile.photoUrl,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '${target.profile.displayName}\n${Fmt.km(target.distanceKm)}',
                                  ),
                                ),
                                IconButton.filled(
                                  style: IconButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                  ),
                                  onPressed: () =>
                                      Launcher.call(target.profile.phone),
                                  icon: const Icon(Icons.call, size: 20),
                                ),
                              ],
                            ),
                          ),
                        ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryDark,
                        ),
                        onPressed: () {
                          final loc = target?.profile.location ?? r.location;
                          Launcher.directions(loc.latitude, loc.longitude);
                        },
                        child: const Text('Navigate via Google Maps'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.location_on, color: c, size: 18),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          item(const Color(0xFF8E44AD), 'Request'),
          item(AppColors.primary, 'Donors'),
          item(const Color(0xFF3399FF), 'Hospitals'),
        ],
      ),
    );
  }
}
