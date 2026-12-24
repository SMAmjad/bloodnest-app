import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/location_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../providers/providers.dart';
import 'location_picker_screen.dart';

/// Shows the chosen location with buttons to use GPS or pick on the map.
class LocationField extends ConsumerStatefulWidget {
  const LocationField({
    super.key,
    required this.value,
    required this.onChanged,
    this.hint = 'Set your location',
    this.autoDetect = false,
    this.errorText,
  });

  final PickedLocation? value;
  final ValueChanged<PickedLocation> onChanged;
  final String hint;

  /// Fetch the current location as soon as the field appears.
  final bool autoDetect;
  final String? errorText;

  @override
  ConsumerState<LocationField> createState() => _LocationFieldState();
}

class _LocationFieldState extends ConsumerState<LocationField> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoDetect && widget.value == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _useGps(quiet: true));
    }
  }

  Future<void> _useGps({bool quiet = false}) async {
    setState(() => _busy = true);
    final service = ref.read(locationServiceProvider);
    try {
      final point = await service.currentLocation();
      final address = await service.addressFor(point);
      widget.onChanged(PickedLocation(point, address));
    } on LocationException catch (e) {
      if (!mounted) return;
      if (quiet && e.issue == LocationIssue.denied) return;
      context.showSnack(e.message, error: true);
      if (e.issue != LocationIssue.denied) {
        await service.openSettingsFor(e.issue);
      }
    } catch (_) {
      if (mounted && !quiet) {
        context.showSnack('Couldn\'t get your location.', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickOnMap() async {
    final picked = await context.push<PickedLocation>(
      '/pick-location',
      extra: widget.value,
    );
    if (picked != null) widget.onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    final text = v == null
        ? widget.hint
        : (v.address.isEmpty
              ? '${v.point.latitude.toStringAsFixed(4)}, '
                    '${v.point.longitude.toStringAsFixed(4)}'
              : v.address);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.only(left: 12),
          decoration: BoxDecoration(
            color: AppColors.inputFill,
            borderRadius: BorderRadius.circular(12),
            border: widget.errorText == null
                ? null
                : Border.all(color: AppColors.primaryDark),
          ),
          child: Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                color: v == null ? AppColors.textHint : AppColors.secondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: v == null
                        ? AppColors.textHint
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                IconButton(
                  tooltip: 'Use current location',
                  onPressed: _useGps,
                  icon: const Icon(Icons.my_location, size: 20),
                ),
              IconButton(
                tooltip: 'Pick on map',
                onPressed: _busy ? null : _pickOnMap,
                icon: const Icon(Icons.map_outlined, size: 20),
              ),
            ],
          ),
        ),
        if (widget.errorText != null)
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 6),
            child: Text(
              widget.errorText!,
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }
}
