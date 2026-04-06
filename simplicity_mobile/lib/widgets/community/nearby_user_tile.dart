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
  final VoidCallback onConnect;

  const NearbyUserTile({
    super.key,
    required this.user,
    required this.status,
    required this.isSendingRequest,
    required this.onConnect,
  });

  @override
  Widget build(BuildContext context) {
    final canRequest =
        status == NearbyConnectionStatus.none && !isSendingRequest;
    final label = _actionLabel(status, isSendingRequest);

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
            onPressed: canRequest ? onConnect : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: BorderSide(
                color: canRequest
                    ? AppColors.primary
                    : AppColors.borderStrong.withValues(alpha: 0.55),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              minimumSize: const Size(132, 34),
            ),
            child: isSendingRequest
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  )
                : Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: canRequest
                          ? AppColors.primary
                          : AppColors.textMuted,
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

String _actionLabel(NearbyConnectionStatus status, bool isSendingRequest) {
  if (isSendingRequest) return 'Connect';
  switch (status) {
    case NearbyConnectionStatus.pendingOutgoing:
      return 'Requested';
    case NearbyConnectionStatus.pendingIncoming:
      return 'Respond in Requests';
    case NearbyConnectionStatus.active:
      return 'Connected';
    case NearbyConnectionStatus.none:
      return 'Connect';
  }
}
