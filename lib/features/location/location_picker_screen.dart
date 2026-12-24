import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/location_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../providers/providers.dart';

class PickedLocation {
  const PickedLocation(this.point, this.address);
  final GeoPoint point;
  final String address;
}

/// Lets the user drag the map under a fixed pin to choose a location.
/// Pops with a [PickedLocation].
class LocationPickerScreen extends ConsumerStatefulWidget {
  const LocationPickerScreen({super.key, this.initial});
  final PickedLocation? initial;

  static const fallback = GeoPoint(24.8607, 67.0011); // Karachi

  @override
  ConsumerState<LocationPickerScreen> createState() =>
      _LocationPickerScreenState();
}

class _LocationPickerScreenState extends ConsumerState<LocationPickerScreen> {
  GoogleMapController? _map;
  late GeoPoint _point;
  String _address = '';
  bool _resolving = false;
  bool _locating = false;
  bool _hasPermission = false;

  @override
  void initState() {
    super.initState();
    _point = widget.initial?.point ?? LocationPickerScreen.fallback;
    _address = widget.initial?.address ?? '';
    _location.hasPermission().then((ok) {
      if (mounted) setState(() => _hasPermission = ok);
    });
    if (widget.initial == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _useMyLocation());
    }
  }

  LocationService get _location => ref.read(locationServiceProvider);

  Future<void> _moveCameraTo(GeoPoint p) async => _map?.animateCamera(
    CameraUpdate.newLatLngZoom(LatLng(p.latitude, p.longitude), 16),
  );

  Future<void> _useMyLocation() async {
    setState(() => _locating = true);
    try {
      final here = await _location.currentLocation();
      if (!mounted) return;
      setState(() {
        _point = here;
        _hasPermission = true;
      });
      // If the map isn't ready yet, onMapCreated moves it to _point.
      await _moveCameraTo(here);
      await _resolveAddress();
    } on LocationException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    } catch (_) {
      if (mounted) {
        context.showSnack('Couldn\'t get your location.', error: true);
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _resolveAddress() async {
    setState(() => _resolving = true);
    final target = _point;
    final address = await _location.addressFor(target);
    if (!mounted || target != _point) return;
    setState(() {
      _address = address;
      _resolving = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choose location')),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: LatLng(_point.latitude, _point.longitude),
              zoom: 15,
            ),
            onMapCreated: (c) {
              _map = c;
              _moveCameraTo(_point);
            },
            myLocationEnabled: _hasPermission,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            onCameraMove: (p) =>
                _point = GeoPoint(p.target.latitude, p.target.longitude),
            onCameraIdle: _resolveAddress,
          ),
          // Fixed pin in the centre of the map.
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 40),
                child: Icon(
                  Icons.location_on_rounded,
                  size: 48,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 170,
            child: FloatingActionButton.small(
              heroTag: 'my-location',
              backgroundColor: Colors.white,
              onPressed: _locating ? null : _useMyLocation,
              child: _locating
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location, color: AppColors.secondary),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              child: Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(color: Color(0x22000000), blurRadius: 16),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.place_outlined,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _resolving
                                ? 'Finding address…'
                                : (_address.isEmpty
                                      ? 'Move the map to set the pin'
                                      : _address),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () =>
                          Navigator.of(context)
                              .pop(PickedLocation(_point, _address)),
                      child: const Text('Confirm location'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
