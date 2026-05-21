import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/personalization_suggestion.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';

class AiCoachRecommendationCard extends StatelessWidget {
  final PersonalizationSuggestion suggestion;
  final bool featured;
  final bool submitting;
  final bool isApplyLocked;
  final ValueChanged<PersonalizationSuggestionOutcome>? onOutcome;

  const AiCoachRecommendationCard({
    super.key,
    required this.suggestion,
    this.featured = false,
    this.submitting = false,
    this.isApplyLocked = false,
    this.onOutcome,
  });

  @override
  Widget build(BuildContext context) {
    final chips = suggestion.metricChips;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.all(featured ? AppSpacing.md : AppSpacing.sm),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(
          featured ? AppRadii.xxl : AppRadii.lg,
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary.withValues(alpha: featured ? 0.34 : 0.22),
            const Color(0xFF221116),
            AppColors.card,
          ],
          stops: const [0.0, 0.42, 1.0],
        ),
        border: Border.all(
          color: AppColors.primaryAccent.withValues(
            alpha: featured ? 0.34 : 0.22,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: featured ? 0.22 : 0.12),
            blurRadius: featured ? 24 : 16,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.30),
            blurRadius: 22,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: featured ? 42 : 34,
                height: featured ? 42 : 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      featured
                          ? 'AI Coach Recommendation'
                          : suggestion.typeLabel,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s3),
                    Text(
                      suggestion.coachHeadline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        color: Colors.white,
                        fontSize: featured ? 18 : 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              _StatusPill(suggestion: suggestion),
            ],
          ),
          SizedBox(height: featured ? AppSpacing.md : AppSpacing.sm),
          Text(
            suggestion.title,
            style: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white,
              fontSize: featured ? 17 : 14,
              height: 1.18,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (suggestion.body.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s6),
            Text(
              suggestion.body,
              maxLines: featured ? 3 : 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: featured ? 13 : 12,
                height: 1.35,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.20),
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Why this suggestion',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    color: AppColors.primaryAccent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  suggestion.whyText,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 12,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (chips.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: chips
                  .map(
                    (chip) => _MetricChip(label: chip.label, value: chip.value),
                  )
                  .toList(growable: false),
            ),
          ],
          if (suggestion.isPending && onOutcome != null) ...[
            const SizedBox(height: AppSpacing.md),
            _ActionRow(
              submitting: submitting,
              isApplyLocked: isApplyLocked,
              onOutcome: onOutcome!,
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final PersonalizationSuggestion suggestion;

  const _StatusPill({required this.suggestion});

  @override
  Widget build(BuildContext context) {
    final color = suggestion.status == PersonalizationSuggestionStatus.accepted
        ? AppColors.success
        : suggestion.status == PersonalizationSuggestionStatus.rejected
        ? AppColors.danger
        : suggestion.status == PersonalizationSuggestionStatus.dismissed
        ? const Color(0xFFFFC857)
        : AppColors.primaryAccent;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadii.xs),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Text(
        suggestion.statusLabel,
        style: TextStyle(
          fontFamily: 'Barlow',
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  final String label;
  final String value;

  const _MetricChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.s6,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white.withValues(alpha: 0.52),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: AppSpacing.s6),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final bool submitting;
  final bool isApplyLocked;
  final ValueChanged<PersonalizationSuggestionOutcome> onOutcome;

  const _ActionRow({
    required this.submitting,
    required this.isApplyLocked,
    required this.onOutcome,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: submitting
                ? null
                : () => onOutcome(PersonalizationSuggestionOutcome.accepted),
            style: ElevatedButton.styleFrom(
              backgroundColor: isApplyLocked
                  ? const Color(0xFF3A272D)
                  : AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.md),
                side: isApplyLocked
                    ? const BorderSide(color: AppColors.primaryAccent)
                    : BorderSide.none,
              ),
            ),
            icon: submitting
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(
                    isApplyLocked ? Icons.lock_rounded : Icons.check_rounded,
                    size: 17,
                  ),
            label: Text(
              isApplyLocked ? 'Premium' : 'Apply',
              style: const TextStyle(
                fontFamily: 'Barlow',
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: OutlinedButton(
            onPressed: submitting
                ? null
                : () => onOutcome(PersonalizationSuggestionOutcome.dismissed),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.md),
              ),
            ),
            child: const Text(
              'Not now',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        IconButton(
          onPressed: submitting
              ? null
              : () => onOutcome(PersonalizationSuggestionOutcome.rejected),
          icon: const Icon(Icons.close_rounded, color: Colors.white54),
          tooltip: 'Reject',
        ),
      ],
    );
  }
}
