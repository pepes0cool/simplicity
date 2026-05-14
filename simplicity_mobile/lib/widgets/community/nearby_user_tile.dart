import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/community.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';

class NearbyUserTile extends StatelessWidget {
  final NearbyUser user;
  final NearbyConnectionStatus status;
  final bool isSendingRequest;
  final bool isCancellingRequest;
  final bool isDisconnecting;
  final String? connectLabel;
  final VoidCallback onConnect;
  final VoidCallback? onCooldownInfoTap;
  final VoidCallback? onCancel;
  final VoidCallback? onDisconnect;

  const NearbyUserTile({
    super.key,
    required this.user,
    required this.status,
    required this.isSendingRequest,
    this.connectLabel,
    required this.onConnect,
    this.onCooldownInfoTap,
    this.isCancellingRequest = false,
    this.isDisconnecting = false,
    this.onCancel,
    this.onDisconnect,
  });

  @override
  Widget build(BuildContext context) {
    final isOutgoing = status == NearbyConnectionStatus.pendingOutgoing;
    final isActive = status == NearbyConnectionStatus.active;
    final isConnectState =
        status == NearbyConnectionStatus.none ||
        status == NearbyConnectionStatus.rejected;
    final isBusy = isSendingRequest || isCancellingRequest || isDisconnecting;

    final canConnect = isConnectState && !isBusy && onCooldownInfoTap == null;
    final canCancel = isOutgoing && !isBusy && onCancel != null;
    final canDisconnect = isActive && !isBusy && onDisconnect != null;
    final canShowCooldownInfo =
        isConnectState && !isBusy && onCooldownInfoTap != null;

    final label = _actionLabel(
      status,
      isSendingRequest,
      isCancellingRequest,
      isDisconnecting,
      connectLabel: connectLabel,
      hasCooldownInfo: canShowCooldownInfo,
    );

    Color buttonColor() {
      if (isActive) return AppColors.success;
      if (isOutgoing) return const Color(0xFFFFB347);
      if (canShowCooldownInfo) {
        return AppColors.textSecondary;
      }
      return AppColors.primary;
    }

    Color borderColor() {
      if (canConnect) return AppColors.primary;
      if (canShowCooldownInfo) {
        return AppColors.borderStrong.withValues(alpha: 0.55);
      }
      if (isOutgoing) return const Color(0xFFFFB347).withValues(alpha: 0.75);
      if (isActive) return AppColors.success.withValues(alpha: 0.75);
      return AppColors.borderStrong.withValues(alpha: 0.55);
    }

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          ClipOval(
            child: AppNetworkImage(
              imageUrl: user.profilePictureUrl,
              width: 44,
              height: 44,
              fallback: Container(
                width: 44,
                height: 44,
                color: AppColors.inputBackground,
                child: const Icon(
                  Icons.person_outline_rounded,
                  color: Colors.white70,
                  size: 22,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyStrong.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  _subtitle(user),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          OutlinedButton(
            onPressed: canConnect
                ? onConnect
                : canCancel
                ? onCancel
                : canDisconnect
                ? onDisconnect
                : canShowCooldownInfo
                ? onCooldownInfoTap
                : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: buttonColor(),
              side: BorderSide(color: borderColor()),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              minimumSize: const Size(96, 34),
            ),
            child: isBusy
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: isDisconnecting
                          ? AppColors.success
                          : isCancellingRequest
                          ? const Color(0xFFFFB347)
                          : AppColors.primary,
                    ),
                  )
                : Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: buttonColor(),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

String _subtitle(NearbyUser user) {
  final role = user.role.trim();
  final distance = user.distanceKm;
  if (distance == null) return role.isEmpty ? 'Nearby user' : role;
  final distanceText = '${distance.toStringAsFixed(1)} km away';
  if (role.isEmpty) return distanceText;
  return '$role • $distanceText';
}

String _actionLabel(
  NearbyConnectionStatus status,
  bool isSendingRequest,
  bool isCancellingRequest,
  bool isDisconnecting, {
  String? connectLabel,
  bool hasCooldownInfo = false,
}) {
  if (isDisconnecting) return 'Connected';
  if (isSendingRequest) return 'Connect';
  if (isCancellingRequest) return 'Cancel';
  switch (status) {
    case NearbyConnectionStatus.pendingOutgoing:
      return 'Cancel';
    case NearbyConnectionStatus.pendingIncoming:
      return 'Respond in Requests';
    case NearbyConnectionStatus.active:
      return 'Connected';
    case NearbyConnectionStatus.rejected:
      return connectLabel ?? (hasCooldownInfo ? 'Try later' : 'Connect again');
    case NearbyConnectionStatus.none:
      return connectLabel ?? (hasCooldownInfo ? 'Try later' : 'Connect');
  }
}
