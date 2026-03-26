import 'package:flutter/material.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/services/api_service.dart';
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
    _loadProfile();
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

  @override
  Widget build(BuildContext context) {
    final name = _displayName(_profile);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: homeCardColor,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              image: DecorationImage(
                image: AssetImage(Assets.images.avatar.path),
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name == null ? 'Hello!' : 'Hello $name!',
                style: homeTextStyle(size: 16, color: homeSoftTextColor),
              ),
              const SizedBox(height: 5),
              Text(
                'Ready to workout?',
                style: homeTextStyle(size: 18, weight: FontWeight.w600),
              ),
            ],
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
