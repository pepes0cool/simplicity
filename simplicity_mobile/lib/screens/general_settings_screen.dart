import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/user_settings.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/services/user_settings_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';

class GeneralSettingsScreen extends StatefulWidget {
  final UserSettings initialSettings;

  const GeneralSettingsScreen({super.key, required this.initialSettings});

  @override
  State<GeneralSettingsScreen> createState() => _GeneralSettingsScreenState();
}

class _GeneralSettingsScreenState extends State<GeneralSettingsScreen> {
  late String _theme;
  late String _unitSystem;
  late bool _pushNotificationsEnabled;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _theme = widget.initialSettings.theme;
    _unitSystem = widget.initialSettings.unitSystem;
    _pushNotificationsEnabled = widget.initialSettings.pushNotificationsEnabled;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final updated = await UserSettingsService.instance.update(
        widget.initialSettings.copyWith(
          theme: _theme,
          unitSystem: _unitSystem,
          pushNotificationsEnabled: _pushNotificationsEnabled,
        ),
      );
      if (!mounted) return;
      Navigator.pop(context, updated);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ApiService.friendlyError(error))));
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.inputBackground,
      appBar: AppBar(
        backgroundColor: AppColors.inputBackground,
        foregroundColor: Colors.white,
        title: const Text('General setting'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _OptionCard(
            title: 'Theme',
            options: const {
              'system': 'System',
              'dark': 'Dark',
              'light': 'Light',
            },
            value: _theme,
            onChanged: (value) => setState(() => _theme = value),
          ),
          const SizedBox(height: AppSpacing.md),
          _OptionCard(
            title: 'Unit system',
            options: const {'metric': 'Metric', 'imperial': 'Imperial'},
            value: _unitSystem,
            onChanged: (value) => setState(() => _unitSystem = value),
          ),
          const SizedBox(height: AppSpacing.md),
          SwitchListTile.adaptive(
            value: _pushNotificationsEnabled,
            onChanged: (value) =>
                setState(() => _pushNotificationsEnabled = value),
            title: const Text(
              'Push notifications',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: const Text(
              'Receive activity, challenge, and chat alerts.',
              style: TextStyle(color: Colors.white54),
            ),
            activeThumbColor: AppColors.primary,
            tileColor: const Color(0xFF202226),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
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
                : const Text('Save general settings'),
          ),
        ],
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final String title;
  final Map<String, String> options;
  final String value;
  final ValueChanged<String> onChanged;

  const _OptionCard({
    required this.title,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF202226),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: options.entries.map((entry) {
              final selected = entry.key == value;
              return ChoiceChip(
                label: Text(entry.value),
                selected: selected,
                onSelected: (_) => onChanged(entry.key),
                selectedColor: AppColors.primary,
                backgroundColor: const Color(0xFF2B2E33),
                side: BorderSide.none,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : Colors.white70,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
