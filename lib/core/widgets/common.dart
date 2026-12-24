import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/blood_group.dart';
import '../../models/enums.dart';
import '../../providers/providers.dart';
import '../theme/app_colors.dart';

// ------------------------------------------------------------------ helpers --

extension ContextX on BuildContext {
  void showSnack(String message, {bool error = false}) {
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? AppColors.primaryDark : null,
        ),
      );
  }

  TextTheme get text => Theme.of(this).textTheme;
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Not now'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(96, 44),
            backgroundColor: destructive ? AppColors.primaryDark : null,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

// ------------------------------------------------------------------- brand --

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.height = 44});
  final double height;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/logo.png',
    height: height,
    fit: BoxFit.contain,
    semanticLabel: 'BloodNest',
  );
}

/// App bar used on the main tab screens: logo on the left, bell on the right.
class BrandAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BrandAppBar({super.key, this.showBell = true});
  final bool showBell;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) => AppBar(
    toolbarHeight: 64,
    automaticallyImplyLeading: false,
    centerTitle: false,
    titleSpacing: 16,
    title: const AppLogo(height: 38),
    actions: [if (showBell) const NotificationBell(), const SizedBox(width: 8)],
  );
}

class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(unreadCountProvider).value ?? 0;
    return IconButton(
      tooltip: 'Notifications',
      onPressed: () => context.push('/notifications'),
      icon: Badge(
        isLabelVisible: count > 0,
        backgroundColor: AppColors.primary,
        label: Text(count > 9 ? '9+' : '$count'),
        child: const Icon(Icons.notifications_none_rounded, size: 28),
      ),
    );
  }
}

class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        title.toUpperCase(),
        textAlign: TextAlign.center,
        style: context.text.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
      if (subtitle != null) ...[
        const SizedBox(height: 4),
        Text(
          subtitle!,
          textAlign: TextAlign.center,
          style: context.text.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: const Color(0xFF3A3D42),
          ),
        ),
      ],
    ],
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: context.text.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

// ------------------------------------------------------------------- chips --

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final RequestStatus status;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (status) {
      RequestStatus.pending => (AppColors.warning, AppColors.warningSoft),
      RequestStatus.matched => (AppColors.info, AppColors.infoSoft),
      RequestStatus.completed => (AppColors.success, AppColors.successSoft),
      RequestStatus.cancelled => (
        AppColors.textSecondary,
        AppColors.neutralSoft,
      ),
    };
    return Pill(label: status.label, foreground: fg, background: bg);
  }
}

class UrgencyChip extends StatelessWidget {
  const UrgencyChip(this.urgency, {super.key});
  final Urgency urgency;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (urgency) {
      Urgency.high => (AppColors.primaryDark, AppColors.primarySoft),
      Urgency.medium => (AppColors.warning, AppColors.warningSoft),
      Urgency.low => (AppColors.textSecondary, AppColors.neutralSoft),
    };
    return Pill(
      label: '${urgency.label} urgency',
      foreground: fg,
      background: bg,
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    required this.foreground,
    required this.background,
  });
  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: foreground,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class BloodGroupBadge extends StatelessWidget {
  const BloodGroupBadge(this.group, {super.key, this.size = 44});
  final BloodGroup? group;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: AppColors.primarySoft,
      shape: BoxShape.circle,
    ),
    child: Text(
      group?.label ?? '?',
      style: TextStyle(
        color: AppColors.primary,
        fontWeight: FontWeight.w800,
        fontSize: size * 0.34,
      ),
    ),
  );
}

/// Round avatar: the profile picture when there is one, otherwise initials
/// (or a hospital icon). Falls back to initials if the image fails to load.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({
    super.key,
    required this.initials,
    this.radius = 26,
    this.hospital = false,
    this.photoUrl,
  });
  final String initials;
  final double radius;
  final bool hospital;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: hospital ? AppColors.primary : AppColors.secondarySoft,
      child: hospital
          ? Icon(
              Icons.local_hospital_rounded,
              color: Colors.white,
              size: radius,
            )
          : Text(
              initials,
              style: TextStyle(
                color: AppColors.secondary,
                fontWeight: FontWeight.w700,
                fontSize: radius * 0.7,
              ),
            ),
    );
    final url = photoUrl;
    if (url == null || url.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        url,
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        // Decode at display size to save memory.
        cacheWidth: (radius * 2 * MediaQuery.devicePixelRatioOf(context))
            .round(),
        errorBuilder: (_, _, _) => fallback,
        loadingBuilder: (_, child, progress) =>
            progress == null ? child : fallback,
      ),
    );
  }
}

// ------------------------------------------------------------------ states --

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: CircularProgressIndicator(),
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.textHint),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.text.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    ),
  );
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.cloud_off_rounded,
    title: 'Something went wrong',
    message: _friendly(error),
    action: onRetry == null
        ? null
        : OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(120, 42)),
            onPressed: onRetry,
            child: const Text('Try again'),
          ),
  );

  static String _friendly(Object e) {
    final s = e.toString();
    if (s.contains('permission-denied')) {
      return 'You don\'t have access to this data.';
    }
    if (s.contains('unavailable') || s.contains('network')) {
      return 'Please check your internet connection.';
    }
    if (s.contains('failed-precondition')) {
      return 'The database is still being set up. Please try again shortly.';
    }
    return 'Please try again.';
  }
}

/// Renders loading / error / data states of an [AsyncValue].
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.data,
    this.onRetry,
    this.loading,
  });
  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    if (value.hasValue) return data(value.value as T);
    if (value.hasError) return ErrorView(error: value.error!, onRetry: onRetry);
    return loading ?? const LoadingView();
  }
}

/// Filled button with a built-in progress indicator.
class LoadingButton extends StatelessWidget {
  const LoadingButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.color,
    this.icon,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: color == null
        ? null
        : FilledButton.styleFrom(backgroundColor: color),
    onPressed: loading ? null : onPressed,
    child: loading
        ? const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20),
                const SizedBox(width: 8),
              ],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          ),
  );
}

/// Simple outlined card used for list rows.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}
