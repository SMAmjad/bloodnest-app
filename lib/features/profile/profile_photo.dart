import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../models/user_profile.dart';
import '../../providers/providers.dart';

/// Profile picture with a camera badge. Tapping it lets the user take or
/// choose a photo, crop it (circle), re-crop the current one, or remove it.
class EditableAvatar extends ConsumerStatefulWidget {
  const EditableAvatar({super.key, required this.profile, this.radius = 54});
  final UserProfile profile;
  final double radius;

  @override
  ConsumerState<EditableAvatar> createState() => _EditableAvatarState();
}

enum _PhotoAction { camera, gallery, recrop, remove }

class _EditableAvatarState extends ConsumerState<EditableAvatar> {
  bool _busy = false;

  bool get _hasPhoto => widget.profile.photoUrl?.isNotEmpty ?? false;

  Future<void> _openMenu() async {
    final action = await showModalBottomSheet<_PhotoAction>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Profile photo',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(ctx, _PhotoAction.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(_hasPhoto ? 'Change photo' : 'Choose from gallery'),
              onTap: () => Navigator.pop(ctx, _PhotoAction.gallery),
            ),
            if (_hasPhoto) ...[
              ListTile(
                leading: const Icon(Icons.crop_rounded),
                title: const Text('Edit / crop current photo'),
                onTap: () => Navigator.pop(ctx, _PhotoAction.recrop),
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.primaryDark,
                ),
                title: const Text(
                  'Remove photo',
                  style: TextStyle(color: AppColors.primaryDark),
                ),
                onTap: () => Navigator.pop(ctx, _PhotoAction.remove),
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;

    switch (action) {
      case _PhotoAction.camera:
        await _pick(ImageSource.camera);
      case _PhotoAction.gallery:
        await _pick(ImageSource.gallery);
      case _PhotoAction.recrop:
        await _recrop();
      case _PhotoAction.remove:
        await _remove();
    }
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2000,
        maxHeight: 2000,
        imageQuality: 95,
        preferredCameraDevice: CameraDevice.front,
      );
      if (file != null) await _cropAndUpload(file.path);
    } catch (_) {
      _fail('Couldn\'t open the ${source.name}. Check app permissions.');
    }
  }

  /// Downloads the current picture so it can be cropped again.
  Future<void> _recrop() async {
    setState(() => _busy = true);
    try {
      final target =
          '${Directory.systemTemp.path}/avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final request = await HttpClient().getUrl(
        Uri.parse(widget.profile.photoUrl!),
      );
      final response = await request.close();
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      await response.pipe(File(target).openWrite());
      if (!mounted) return;
      setState(() => _busy = false);
      await _cropAndUpload(target);
    } catch (_) {
      _fail('Couldn\'t load your current photo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cropAndUpload(String path) async {
    final cropped = await ImageCropper().cropImage(
      sourcePath: path,
      maxWidth: 800,
      maxHeight: 800,
      compressQuality: 85,
      aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop photo',
          toolbarColor: AppColors.primary,
          statusBarLight: false,
          toolbarWidgetColor: Colors.white,
          activeControlsWidgetColor: AppColors.primary,
          lockAspectRatio: true,
          cropStyle: CropStyle.circle,
        ),
        IOSUiSettings(
          title: 'Crop photo',
          aspectRatioLockEnabled: true,
          resetAspectRatioEnabled: false,
          aspectRatioPickerButtonHidden: true,
          cropStyle: CropStyle.circle,
        ),
      ],
    );
    if (cropped == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(profileRepositoryProvider)
          .uploadPhoto(widget.profile.uid, File(cropped.path));
      if (mounted) context.showSnack('Profile photo updated');
    } catch (_) {
      _fail('Upload failed. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    final ok = await confirmDialog(
      context,
      title: 'Remove photo?',
      message: 'Your initials will be shown instead.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await ref.read(profileRepositoryProvider).removePhoto(widget.profile.uid);
      if (mounted) context.showSnack('Profile photo removed');
    } catch (_) {
      _fail('Couldn\'t remove the photo. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _fail(String message) {
    if (mounted) context.showSnack(message, error: true);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    return Semantics(
      button: true,
      label: 'Change profile photo',
      child: GestureDetector(
        onTap: _busy ? null : _openMenu,
        child: Stack(
          children: [
            InitialsAvatar(
              initials: p.initials,
              radius: widget.radius,
              hospital: p.isHospital,
              photoUrl: p.photoUrl,
            ),
            if (_busy)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: Color(0x66000000),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                ),
              ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: const Icon(
                  Icons.photo_camera_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
