import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/models/exercise.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';

class ExerciseListTile extends StatelessWidget {
  final ExerciseSummary exercise;
  final String subtitle;
  final String durationLabel;
  final Widget trailing;
  final VoidCallback onTap;

  const ExerciseListTile({
    super.key,
    required this.exercise,
    required this.subtitle,
    required this.durationLabel,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final imageUrl = ApiService.resolveImageUrl(exercise.imageUrl);

    return Material(
      color: const Color(0xFF1A1C20),
      borderRadius: BorderRadius.circular(AppRadii.xl),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadii.md),
                child: SizedBox(
                  width: 72,
                  height: 56,
                  child: AppNetworkImage(
                    imageUrl: imageUrl,
                    width: 72,
                    height: 56,
                    fallback: Image.asset(
                      'assets/images/workout_list.png',
                      fit: BoxFit.cover,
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
                      exercise.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.buttonLabel,
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 12,
                        color: Colors.white60,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s6),
                    Row(
                      children: [
                        const Icon(
                          Icons.watch_later_outlined,
                          size: 13,
                          color: Colors.white54,
                        ),
                        const SizedBox(width: AppSpacing.xxs),
                        Text(
                          durationLabel,
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            fontSize: 12,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s10),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}
