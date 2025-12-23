import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simplicity_mobile/gen/assets.gen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static const String _fontFamily = 'Barlow';

  @override
  Widget build(BuildContext context) {
    final Size screenSize = MediaQuery.of(context).size;
    final double avatarSize =
        (screenSize.width * 0.32).clamp(96.0, 120.0).toDouble();
    final double sectionSpacing =
        (screenSize.height * 0.02).clamp(14.0, 20.0).toDouble();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF0E0F11),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            physics: const BouncingScrollPhysics(),
            child: Column(
              children: [
                _buildHeader(),
                const SizedBox(height: 20),
                _buildAvatar(avatarSize),
                const SizedBox(height: 12),
                const Text(
                  'Username',
                  style: TextStyle(
                    fontFamily: _fontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: sectionSpacing),
                _ProfileSection(
                  items: const [
                    _ProfileItemData(icon: Icons.person_outline, label: 'My profile'),
                    _ProfileItemData(icon: Icons.favorite_border, label: 'My favorite'),
                  ],
                ),
                SizedBox(height: sectionSpacing - 2),
                _ProfileSection(
                  items: const [
                    _ProfileItemData(icon: Icons.fitness_center, label: 'Workout setting'),
                    _ProfileItemData(icon: Icons.settings, label: 'General setting'),
                    _ProfileItemData(icon: Icons.language, label: 'Language option'),
                    _ProfileItemData(icon: Icons.credit_card, label: 'Subscription'),
                    _ProfileItemData(icon: Icons.security, label: 'Privacy & security'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        const SizedBox(width: 40),
        const Expanded(
          child: Center(
            child: Text(
              'PROFILE',
              style: TextStyle(
                fontFamily: _fontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 0.8,
              ),
            ),
          ),
        ),
        IconButton(
          onPressed: () {},
          icon: const Icon(Icons.logout, color: Colors.white),
          splashRadius: 20,
        ),
      ],
    );
  }

  Widget _buildAvatar(double size) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: size + 10,
          height: size + 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white24, width: 1),
          ),
        ),
        CircleAvatar(
          radius: size / 2,
          backgroundImage: AssetImage(Assets.images.avatar.path),
          backgroundColor: const Color(0xFF2C2C2C),
        ),
      ],
    );
  }
}

class _ProfileSection extends StatelessWidget {
  final List<_ProfileItemData> items;

  const _ProfileSection({required this.items});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF161718),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            _ProfileItem(item: items[i]),
            if (i != items.length - 1)
              Divider(color: Colors.white12, height: 1),
          ],
        ],
      ),
    );
  }
}

class _ProfileItemData {
  final IconData icon;
  final String label;

  const _ProfileItemData({
    required this.icon,
    required this.label,
  });
}

class _ProfileItem extends StatelessWidget {
  final _ProfileItemData item;

  const _ProfileItem({required this.item});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Icon(item.icon, color: Colors.white70, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              item.label,
              style: const TextStyle(
                fontFamily: ProfileScreen._fontFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          const Icon(Icons.chevron_right, color: Colors.white54, size: 22),
        ],
      ),
    );
  }
}
