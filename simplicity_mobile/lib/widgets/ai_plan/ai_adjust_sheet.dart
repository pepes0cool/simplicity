import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/ai_backend_plan.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';

Future<AiBackendPlan?> showAiAdjustSheet(
  BuildContext context,
  AiBackendPlan plan,
) {
  return showModalBottomSheet<AiBackendPlan>(
    context: context,
    backgroundColor: AppColors.sheetBackground,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xxl)),
    ),
    builder: (_) => _AiAdjustSheet(plan: plan),
  );
}

class _AdjustAction {
  final IconData icon;
  final String label;
  final String adjustment;

  const _AdjustAction({
    required this.icon,
    required this.label,
    required this.adjustment,
  });
}

const _actions = [
  _AdjustAction(
    icon: Icons.arrow_downward_rounded,
    label: 'Make it easier',
    adjustment: 'easier',
  ),
  _AdjustAction(
    icon: Icons.arrow_upward_rounded,
    label: 'Make it harder',
    adjustment: 'harder',
  ),
  _AdjustAction(
    icon: Icons.remove_rounded,
    label: 'Fewer sessions',
    adjustment: 'fewer_sessions',
  ),
  _AdjustAction(
    icon: Icons.add_rounded,
    label: 'More sessions',
    adjustment: 'more_sessions',
  ),
];

class _AiAdjustSheet extends StatefulWidget {
  final AiBackendPlan plan;

  const _AiAdjustSheet({required this.plan});

  @override
  State<_AiAdjustSheet> createState() => _AiAdjustSheetState();
}

class _AiAdjustSheetState extends State<_AiAdjustSheet> {
  String? _loadingLabel;

  Future<void> _adjust(_AdjustAction action) async {
    if (_loadingLabel != null) return;
    setState(() => _loadingLabel = action.label);
    try {
      final updated = await ApiService.adjustAiPlan(
        widget.plan.id,
        action.adjustment,
      );
      if (mounted) Navigator.of(context).pop(updated);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _loadingLabel = null);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingLabel = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Adjustment failed. Please try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.s14,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
              ),
            ),
            const Text(
              'Adjust plan',
              style: TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: AppSpacing.s3),
            const Text(
              'Simplicity will rebuild your plan with the selected change.',
              style: TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white54,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            ..._actions.map(
              (action) => _ActionTile(
                action: action,
                loading: _loadingLabel == action.label,
                disabled: _loadingLabel != null,
                onTap: () => _adjust(action),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final _AdjustAction action;
  final bool loading;
  final bool disabled;
  final VoidCallback onTap;

  const _ActionTile({
    required this.action,
    required this.loading,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: (disabled && !loading) ? 0.4 : 1.0,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.xs),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: disabled ? null : onTap,
            borderRadius: BorderRadius.circular(AppRadii.lg),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadii.md),
                    ),
                    child: loading
                        ? const Padding(
                            padding: EdgeInsets.all(9),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          )
                        : Icon(action.icon, color: AppColors.primary, size: 18),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      action.label,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  if (!loading)
                    const Icon(
                      Icons.chevron_right,
                      color: Colors.white38,
                      size: 18,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
