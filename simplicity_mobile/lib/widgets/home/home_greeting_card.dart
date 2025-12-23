import 'package:flutter/material.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';
import 'package:simplicity_mobile/models/signup_data.dart';
import 'package:simplicity_mobile/services/api_service.dart';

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
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF2B171B).withOpacity(0.92),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.2), width: 1.2),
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
                style: const TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Ready to workout?',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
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
