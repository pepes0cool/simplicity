import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/personalization_suggestion.dart';
import 'package:simplicity_mobile/models/subscription.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';
import 'package:simplicity_mobile/utils/premium_access.dart';
import 'package:simplicity_mobile/widgets/personalization/ai_coach_recommendation_card.dart';

class PersonalizationSuggestionsSection extends StatefulWidget {
  final bool featuredOnHome;
  final bool showHistory;
  final int? maxPending;

  const PersonalizationSuggestionsSection({
    super.key,
    this.featuredOnHome = false,
    this.showHistory = false,
    this.maxPending,
  });

  @override
  State<PersonalizationSuggestionsSection> createState() =>
      _PersonalizationSuggestionsSectionState();
}

class _PersonalizationSuggestionsSectionState
    extends State<PersonalizationSuggestionsSection>
    with TickerProviderStateMixin {
  bool _loading = true;
  String? _error;
  List<PersonalizationSuggestion> _suggestions = const [];
  final Set<int> _submittingIds = <int>{};
  bool _canApplySuggestions = false;

  @override
  void initState() {
    super.initState();
    _loadSuggestions();
  }

  Future<void> _loadSuggestions({bool forceRefresh = false}) async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiService.listPersonalizationSuggestions(forceRefresh: forceRefresh),
        ApiService.getMyEntitlements(forceRefresh: forceRefresh),
      ]);
      final suggestions = results[0] as List<PersonalizationSuggestion>;
      final entitlements = results[1] as EntitlementsSnapshot;
      if (!mounted) return;
      setState(() {
        _suggestions = suggestions;
        _canApplySuggestions = entitlements.hasFeatureAccess(
          premiumFeatureAiPersonalizationApply,
        );
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(
          error,
          fallback: 'Unable to load AI coach recommendations.',
        );
        _loading = false;
      });
    }
  }

  List<PersonalizationSuggestion> get _pendingSuggestions {
    final pending = _suggestions.where((item) => item.isPending).toList();
    final max = widget.maxPending;
    if (max == null || pending.length <= max) return pending;
    return pending.take(max).toList(growable: false);
  }

  List<PersonalizationSuggestion> get _resolvedSuggestions {
    return _suggestions
        .where((item) => item.isResolved)
        .toList(growable: false);
  }

  Future<void> _submitOutcome(
    PersonalizationSuggestion suggestion,
    PersonalizationSuggestionOutcome outcome,
  ) async {
    if (_submittingIds.contains(suggestion.id)) return;
    if (outcome == PersonalizationSuggestionOutcome.accepted &&
        !_canApplySuggestions) {
      final unlocked = await ensurePremiumFeatureAccess(
        context,
        featureKey: premiumFeatureAiPersonalizationApply,
        sourceLabel:
            'Upgrade to Premium to let AI Coach update your plan automatically.',
      );
      if (!mounted || !unlocked) return;
      setState(() => _canApplySuggestions = true);
    }
    setState(() => _submittingIds.add(suggestion.id));
    try {
      final updated = await ApiService.submitPersonalizationSuggestionOutcome(
        suggestion.id,
        outcome,
      );
      if (!mounted) return;
      setState(() {
        _suggestions = _suggestions
            .map((item) => item.id == updated.id ? updated : item)
            .toList(growable: false);
      });
      _showCoachFeedback(outcome);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              error,
              fallback: 'AI Coach could not save that response.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _submittingIds.remove(suggestion.id));
      }
    }
  }

  void _showCoachFeedback(PersonalizationSuggestionOutcome outcome) {
    final message = switch (outcome) {
      PersonalizationSuggestionOutcome.accepted =>
        'AI Coach updated your plan.',
      PersonalizationSuggestionOutcome.dismissed =>
        'Recommendation saved for later.',
      PersonalizationSuggestionOutcome.rejected =>
        'AI Coach learned from your feedback.',
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.surface,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: BorderSide(color: AppColors.primary.withValues(alpha: 0.32)),
        ),
        content: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withValues(alpha: 0.16),
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: AppColors.primaryAccent,
                size: 17,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.featuredOnHome) return _buildFeaturedHome();
    return _buildPlanSection();
  }

  Widget _buildFeaturedHome() {
    if (_loading) return const _RecommendationLoadingCard(featured: true);
    if (_error != null) {
      return _RecommendationErrorCard(onRetry: _loadSuggestions);
    }
    final pending = _pendingSuggestions;
    if (pending.isEmpty) return const SizedBox.shrink();
    final suggestion = pending.first;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: AiCoachRecommendationCard(
        key: ValueKey('${suggestion.id}-${suggestion.statusLabel}'),
        suggestion: suggestion,
        featured: true,
        submitting: _submittingIds.contains(suggestion.id),
        isApplyLocked: !_canApplySuggestions,
        onOutcome: (outcome) => _submitOutcome(suggestion, outcome),
      ),
    );
  }

  Widget _buildPlanSection() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: _RecommendationLoadingCard(featured: false),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: _RecommendationErrorCard(onRetry: _loadSuggestions),
      );
    }

    final pending = _pendingSuggestions;
    final resolved = _resolvedSuggestions;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            title: 'Pending AI recommendations',
            subtitle:
                'Your coach is adapting the plan from live progress signals.',
          ),
          const SizedBox(height: AppSpacing.sm),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: pending.isEmpty
                ? const _EmptyPanel(
                    key: ValueKey('empty-pending'),
                    title: 'No new recommendations right now',
                    subtitle:
                        'Your AI coach will surface changes when your progress data shows a clear opportunity.',
                  )
                : Column(
                    key: ValueKey(
                      'pending-${pending.map((e) => e.id).join('-')}',
                    ),
                    children: pending
                        .map(
                          (suggestion) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: AiCoachRecommendationCard(
                              suggestion: suggestion,
                              submitting: _submittingIds.contains(
                                suggestion.id,
                              ),
                              isApplyLocked: !_canApplySuggestions,
                              onOutcome: (outcome) =>
                                  _submitOutcome(suggestion, outcome),
                            ),
                          ),
                        )
                        .toList(growable: false),
                  ),
          ),
          if (widget.showHistory) ...[
            const SizedBox(height: AppSpacing.lg),
            _SectionHeader(
              title: 'Personalization History',
              subtitle:
                  'Applied and dismissed recommendations show the learning loop.',
            ),
            const SizedBox(height: AppSpacing.sm),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: resolved.isEmpty
                  ? const _EmptyPanel(
                      key: ValueKey('empty-history'),
                      title: 'Applied recommendations will appear here',
                      subtitle:
                          'After you respond, this log shows how your AI coach learned from the decision.',
                    )
                  : Column(
                      key: ValueKey(
                        'history-${resolved.map((e) => e.id).join('-')}',
                      ),
                      children: resolved
                          .take(5)
                          .map(
                            (suggestion) => Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: AiCoachRecommendationCard(
                                suggestion: suggestion,
                              ),
                            ),
                          )
                          .toList(growable: false),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionHeader({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'Barlow',
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          subtitle,
          style: const TextStyle(
            fontFamily: 'Barlow',
            color: Colors.white54,
            fontSize: 12,
            height: 1.35,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _RecommendationLoadingCard extends StatelessWidget {
  final bool featured;

  const _RecommendationLoadingCard({required this.featured});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(featured ? AppSpacing.md : AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(
          featured ? AppRadii.xxl : AppRadii.lg,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: const [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary,
            ),
          ),
          SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'AI Coach is checking your latest signals…',
              style: TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white70,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecommendationErrorCard extends StatelessWidget {
  final Future<void> Function({bool forceRefresh}) onRetry;

  const _RecommendationErrorCard({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.24)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: AppColors.danger,
            size: 18,
          ),
          const SizedBox(width: AppSpacing.sm),
          const Expanded(
            child: Text(
              'AI Coach recommendations are unavailable right now.',
              style: TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white70,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(
            onPressed: () => onRetry(forceRefresh: true),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _EmptyPanel extends StatelessWidget {
  final String title;
  final String subtitle;

  const _EmptyPanel({super.key, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.12),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: AppColors.primaryAccent,
              size: 18,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white54,
                    fontSize: 12,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
