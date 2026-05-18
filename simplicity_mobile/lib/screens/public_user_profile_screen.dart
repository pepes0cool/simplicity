import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/public_user_profile.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/theme/app_text_styles.dart';
import 'package:simplicity_mobile/utils/friendly_error_message.dart';

class PublicUserProfileScreen extends StatefulWidget {
  final int userId;

  const PublicUserProfileScreen({super.key, required this.userId});

  @override
  State<PublicUserProfileScreen> createState() =>
      _PublicUserProfileScreenState();
}

class _PublicUserProfileScreenState extends State<PublicUserProfileScreen> {
  PublicUserProfile? _profile;
  bool _isLoading = true;
  bool _actionBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final profile = await ApiService.fetchPublicUserProfile(widget.userId);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyErrorMessage(
          e,
          fallback: 'Unable to load this profile. Please try again.',
        );
        _isLoading = false;
      });
    }
  }

  Future<void> _runConnectionAction(Future<void> Function() action) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await action();
      await _loadProfile();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            friendlyErrorMessage(
              e,
              fallback: 'Unable to update connection. Please try again.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBackground,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeaderBar(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              behavior: HitTestBehavior.opaque,
              child: const Align(
                alignment: Alignment.centerLeft,
                child: Icon(
                  Icons.arrow_back_ios_new,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
          const Expanded(
            child: Text(
              'PROFILE',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 36),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primaryAccent),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(color: Colors.white70),
              ),
              const SizedBox(height: AppSpacing.md),
              _PrimaryButton(label: 'Retry', onTap: _loadProfile),
            ],
          ),
        ),
      );
    }

    final profile = _profile;
    if (profile == null) return const SizedBox.shrink();

    return RefreshIndicator(
      color: AppColors.primaryAccent,
      backgroundColor: AppColors.surface,
      onRefresh: _loadProfile,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _buildProfileHero(profile),
          const SizedBox(height: AppSpacing.lg),
          _buildConnectionButton(profile),
          const SizedBox(height: AppSpacing.lg),
          if (profile.isPrivate)
            _buildPrivateCard()
          else ...[
            _buildGoals(profile),
            const SizedBox(height: AppSpacing.md),
            if (profile.forum != null) _buildForumCard(profile.forum!),
            if (profile.workoutStats != null) ...[
              const SizedBox(height: AppSpacing.md),
              _buildWorkoutCard(profile.workoutStats!),
            ],
            if (profile.nutrition != null) ...[
              const SizedBox(height: AppSpacing.md),
              _buildNutritionCard(profile.nutrition!),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildProfileHero(PublicUserProfile profile) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: AppColors.surface,
            backgroundImage: profile.avatarUrl.isNotEmpty
                ? NetworkImage(profile.avatarUrl)
                : null,
            child: profile.avatarUrl.isEmpty
                ? Text(
                    _initials(profile.displayName),
                    style: AppTextStyles.sectionTitle.copyWith(fontSize: 22),
                  )
                : null,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.displayName.isEmpty
                      ? 'Simplicity user'
                      : profile.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.sectionTitle.copyWith(fontSize: 20),
                ),
                const SizedBox(height: 6),
                if (profile.role.isNotEmpty)
                  Text(
                    _prettyLabel(profile.role),
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.primaryAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (profile.isPrivate) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Private profile',
                    style: AppTextStyles.caption.copyWith(
                      color: Colors.white54,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectionButton(PublicUserProfile profile) {
    if (profile.connectionStatus == 'SELF') return const SizedBox.shrink();

    String label;
    VoidCallback? onTap;
    Color color = AppColors.primaryAccent;

    if (profile.isConnected) {
      label = 'Disconnect';
      color = Colors.white.withValues(alpha: 0.10);
      onTap = () => _runConnectionAction(
        () async => ApiService.disconnectConnection(profile.userId),
      );
    } else if (profile.isPendingOutgoing) {
      label = 'Cancel Request';
      color = Colors.white.withValues(alpha: 0.10);
      onTap = () => _runConnectionAction(
        () async => ApiService.cancelConnectionRequest(profile.userId),
      );
    } else if (profile.isPendingIncoming) {
      label = 'Accept Request';
      onTap = () => _runConnectionAction(
        () async => ApiService.acceptConnection(profile.userId),
      );
    } else {
      label = 'Connect';
      onTap = () => _runConnectionAction(
        () async => ApiService.sendConnectionRequest(
          targetId: profile.userId,
          connectionType: 'FRIEND',
        ),
      );
    }

    return _PrimaryButton(
      label: _actionBusy ? 'Please wait...' : label,
      onTap: _actionBusy ? null : onTap,
      backgroundColor: color,
    );
  }

  Widget _buildPrivateCard() {
    return _InfoCard(
      icon: Icons.lock_outline_rounded,
      title: 'This profile is private',
      child: Text(
        'This user has chosen to keep their profile details hidden.',
        style: AppTextStyles.body.copyWith(color: Colors.white70),
      ),
    );
  }

  Widget _buildGoals(PublicUserProfile profile) {
    if (profile.goals.isEmpty) return const SizedBox.shrink();
    return _InfoCard(
      icon: Icons.flag_outlined,
      title: 'Goals',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: profile.goals
            .map(
              (goal) => Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primaryAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Text(
                  _prettyLabel(goal),
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.primaryAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildForumCard(PublicProfileForum forum) {
    return _InfoCard(
      icon: Icons.forum_outlined,
      title: 'Forum activity',
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _StatTile(label: 'Posts', value: '${forum.postCount}'),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _StatTile(
                  label: 'Comments',
                  value: '${forum.commentCount}',
                ),
              ),
            ],
          ),
          if (forum.latestPostTitle.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Latest: ${forum.latestPostTitle}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.body.copyWith(color: Colors.white70),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWorkoutCard(PublicProfileWorkout workout) {
    return _InfoCard(
      icon: Icons.fitness_center_outlined,
      title: 'Workout stats',
      child: Row(
        children: [
          Expanded(
            child: _StatTile(
              label: 'Sessions',
              value: '${workout.totalSessions}',
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _StatTile(
              label: 'Calories',
              value: workout.totalCaloriesBurned.round().toString(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNutritionCard(PublicProfileNutrition nutrition) {
    return _InfoCard(
      icon: Icons.restaurant_menu_outlined,
      title: 'Meal plan',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (nutrition.latestMealPlanTitle.isNotEmpty)
            Text(
              nutrition.latestMealPlanTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodyStrong,
            )
          else
            Text(
              'No shared meal plan yet',
              style: AppTextStyles.body.copyWith(color: Colors.white70),
            ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Logged days',
                  value: '${nutrition.loggedDays}',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _StatTile(
                  label: 'Avg kcal',
                  value: nutrition.averageCalories.round().toString(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty);
    final initials = parts.take(2).map((e) => e[0].toUpperCase()).join();
    return initials.isEmpty ? '?' : initials;
  }

  String _prettyLabel(String value) {
    return value
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _InfoCard({
    required this.icon,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primaryAccent, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Text(
                title,
                style: AppTextStyles.bodyStrong.copyWith(fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;

  const _StatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(color: Colors.white54),
          ),
        ],
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Color backgroundColor;

  const _PrimaryButton({
    required this.label,
    required this.onTap,
    this.backgroundColor = AppColors.primaryAccent,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: onTap == null
              ? Colors.white.withValues(alpha: 0.08)
              : backgroundColor,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Text(label, style: AppTextStyles.buttonLabelStrong),
      ),
    );
  }
}
