import 'package:flutter/material.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/widgets/app_network_image.dart';
import 'package:simplicity_mobile/widgets/home/home_design.dart';

class HomeGreetingCard extends StatefulWidget {
  const HomeGreetingCard({super.key});

  @override
  State<HomeGreetingCard> createState() => _HomeGreetingCardState();
}

class _HomeGreetingCardState extends State<HomeGreetingCard> {
  SignupData? _profile;

  @override
  void initState() {
    super.initState();
    _profile = ApiService.cachedUserProfile;
    ApiService.profileChanges.addListener(_handleProfileChanged);
    if (_profile == null) {
      _loadProfile();
    }
  }

  @override
  void dispose() {
    ApiService.profileChanges.removeListener(_handleProfileChanged);
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await ApiService.fetchUserProfile();
      if (!mounted) return;
      setState(() => _profile = profile);
    } catch (_) {
      // Ignore greeting failures.
    }
  }

  void _handleProfileChanged() {
    if (!mounted) return;
    final profile = ApiService.cachedUserProfile;
    if (profile == null && _profile == null) return;
    setState(() => _profile = profile);
  }

  @override
  Widget build(BuildContext context) {
    final name = _displayName(_profile);
    final avatarUrl = ApiService.resolveWorkoutImageUrl(
      _profile?.profilePictureUrl,
    );
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: homeCardColor,
        borderRadius: BorderRadius.circular(AppRadii.r15),
      ),
      child: Row(
        children: [
          ClipOval(
            child: AppNetworkImage(
              imageUrl: avatarUrl,
              width: 48,
              height: 48,
              fallback: Image.asset(
                Assets.images.avatar.path,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name == null ? 'Hello!' : 'Hello $name!',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: homeTextStyle(size: 16, color: homeSoftTextColor),
                ),
                const SizedBox(height: AppSpacing.s5),
                Text(
                  'Ready to workout?',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: homeTextStyle(size: 18, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String? _displayName(SignupData? profile) {
    final first = profile?.firstName?.trim() ?? '';
    final last = profile?.lastName?.trim() ?? '';
    final name = '$first $last'.trim();
    if (name.isNotEmpty) return name;
    final email = profile?.email.trim() ?? '';
    if (email.isNotEmpty) return email;
    return null;
  }
}
