import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/user_settings.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/services/user_settings_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';

class PrivacySecurityScreen extends StatefulWidget {
  final UserSettings initialSettings;

  const PrivacySecurityScreen({super.key, required this.initialSettings});

  @override
  State<PrivacySecurityScreen> createState() => _PrivacySecurityScreenState();
}

class _PrivacySecurityScreenState extends State<PrivacySecurityScreen> {
  late bool _nearbyDiscoverable;
  late bool _publicProfile;
  late bool _showWorkoutStats;
  late bool _showNutritionStats;
  bool _saving = false;
  UserSettings? _lastSavedSettings;

  @override
  void initState() {
    super.initState();
    _nearbyDiscoverable = widget.initialSettings.nearbyDiscoverable;
    _publicProfile = widget.initialSettings.publicProfile;
    _showWorkoutStats = widget.initialSettings.showWorkoutStats;
    _showNutritionStats = widget.initialSettings.showNutritionStats;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final updated = await UserSettingsService.instance.update(
        widget.initialSettings.copyWith(
          nearbyDiscoverable: _nearbyDiscoverable,
          publicProfile: _publicProfile,
          showWorkoutStats: _showWorkoutStats,
          showNutritionStats: _showNutritionStats,
        ),
      );
      if (!mounted) return;
      setState(() {
        _lastSavedSettings = updated;
        _saving = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Privacy settings saved.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ApiService.friendlyError(error))));
      setState(() => _saving = false);
    }
  }

  UserSettings get _currentSettings =>
      _lastSavedSettings ??
      widget.initialSettings.copyWith(
        nearbyDiscoverable: _nearbyDiscoverable,
        publicProfile: _publicProfile,
        showWorkoutStats: _showWorkoutStats,
        showNutritionStats: _showNutritionStats,
      );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.of(context).pop(_currentSettings);
      },
      child: Scaffold(
        backgroundColor: AppColors.inputBackground,
        appBar: AppBar(
          backgroundColor: AppColors.inputBackground,
          foregroundColor: Colors.white,
          title: const Text('Privacy & security'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _PrivacySwitch(
              title: 'Nearby discoverability',
              subtitle: 'Allow other users to find you in Nearby.',
              value: _nearbyDiscoverable,
              onChanged: (value) => setState(() => _nearbyDiscoverable = value),
            ),
            _PrivacySwitch(
              title: 'Public profile',
              subtitle: 'Let others view your public profile details.',
              value: _publicProfile,
              onChanged: (value) => setState(() => _publicProfile = value),
            ),
            _PrivacySwitch(
              title: 'Show workout stats',
              subtitle: 'Display workout progress on your public profile.',
              value: _showWorkoutStats,
              onChanged: (value) => setState(() => _showWorkoutStats = value),
            ),
            _PrivacySwitch(
              title: 'Show nutrition stats',
              subtitle: 'Display nutrition progress on your public profile.',
              value: _showNutritionStats,
              onChanged: (value) => setState(() => _showNutritionStats = value),
            ),
            const SizedBox(height: 18),
            _PrivacyStatusCard(settings: _currentSettings),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF202226),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white10),
              ),
              child: const Row(
                children: [
                  Icon(Icons.lock_reset_rounded, color: Colors.white54),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Password changes are handled through the sign-in recovery flow.',
                      style: TextStyle(color: Colors.white60),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save privacy settings'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacyStatusCard extends StatelessWidget {
  final UserSettings settings;

  const _PrivacyStatusCard({required this.settings});

  @override
  Widget build(BuildContext context) {
    final nearbyText = settings.nearbyDiscoverable
        ? 'Visible in Nearby search'
        : 'Hidden from Nearby search';
    final profileText = settings.publicProfile
        ? 'Public profile is visible'
        : 'Public profile is private';
    final statsText = settings.publicProfile
        ? [
            if (settings.showWorkoutStats) 'workout stats',
            if (settings.showNutritionStats) 'nutrition stats',
          ].join(' and ')
        : '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF202226),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            settings.publicProfile
                ? Icons.verified_user_rounded
                : Icons.visibility_off_rounded,
            color: AppColors.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Current privacy status',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    nearbyText,
                    profileText,
                    if (statsText.isNotEmpty) 'Showing $statsText',
                    if (settings.publicProfile && statsText.isEmpty)
                      'Stats are hidden',
                  ].join(' • '),
                  style: const TextStyle(color: Colors.white60, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PrivacySwitch extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _PrivacySwitch({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SwitchListTile.adaptive(
        value: value,
        onChanged: onChanged,
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.white54)),
        activeThumbColor: AppColors.primary,
        tileColor: const Color(0xFF202226),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}
