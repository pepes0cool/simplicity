import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';

class AnimatedInputField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? errorText;
  final bool obscureText;
  final bool readOnly;
  final Widget? suffix;
  final String? trailingText;
  final TextInputType keyboardType;
  final TextInputAction? textInputAction;
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final List<TextInputFormatter>? inputFormatters;

  const AnimatedInputField({
    super.key,
    required this.controller,
    required this.label,
    this.errorText,
    this.obscureText = false,
    this.readOnly = false,
    this.suffix,
    this.trailingText,
    this.keyboardType = TextInputType.text,
    this.textInputAction,
    this.onTap,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.inputFormatters,
  });

  @override
  State<AnimatedInputField> createState() => _AnimatedInputFieldState();
}

class _AnimatedInputFieldState extends State<AnimatedInputField> {
  late final FocusNode _focusNode;
  bool _hasFocus = false;

  // Bạn muốn gọn hơn thì để 52; muốn thoáng hơn thì 56.
  static const double _fieldHeight = 52.0;

  // Các token layout (giữ cố định để không lệch baseline/cursor giữa máy)
  static const double _labelTopPadding = 6.0;
  static const double _inputDownShift = 18.0;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_handleFocus);
    _hasFocus = _focusNode.hasFocus;
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocus);
    if (widget.focusNode == null) {
      _focusNode.dispose();
    }
    super.dispose();
  }

  void _handleFocus() {
    if (mounted) setState(() => _hasFocus = _focusNode.hasFocus);
  }

  @override
  Widget build(BuildContext context) {
    const Color baseBorder = AppColors.borderStrong;
    const Color activeOk = AppColors.primary;
    const Color fillColor = AppColors.inputBackground;
    const Color hintColor = Color(0xFF9EA4AA);

    final bool hasError =
        widget.errorText != null && widget.errorText!.isNotEmpty;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.controller,
      builder: (context, value, _) {
        final bool showFloating = _hasFocus || value.text.isNotEmpty;
        final Color activeBorder = hasError ? AppColors.danger : activeOk;

        // Border: error luôn đỏ; còn lại active khi focus hoặc có text (tuỳ thiết kế bạn muốn)
        final bool showActiveBorder = hasError || showFloating;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () {
                // Field tappable toàn bộ
                if (widget.readOnly) {
                  widget.onTap?.call();
                  return;
                }
                if (!_focusNode.hasFocus) _focusNode.requestFocus();
                widget.onTap?.call();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                height: _fieldHeight,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                  border: Border.all(
                    color: showActiveBorder ? activeBorder : baseBorder,
                    width: showActiveBorder ? 1.6 : 1.1,
                  ),
                  boxShadow: _hasFocus
                      ? [
                          BoxShadow(
                            color: activeBorder.withValues(alpha: 0.12),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : const [],
                  color: fillColor,
                ),
                transform: Matrix4.diagonal3Values(
                  _hasFocus ? 1.005 : 1.0,
                  _hasFocus ? 1.005 : 1.0,
                  1.0,
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // LABEL (vừa là placeholder khi empty, vừa là floating label khi focus)
                    IgnorePointer(
                      child: AnimatedPadding(
                        duration: const Duration(milliseconds: 160),
                        curve: Curves.easeOutCubic,
                        padding: EdgeInsets.only(
                          left: 14.w,
                          right: 14.w,
                          top: showFloating ? _labelTopPadding : 0,
                        ),
                        child: AnimatedAlign(
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                          alignment: showFloating
                              ? Alignment.topLeft
                              : Alignment.centerLeft,
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.easeOutCubic,
                            style: TextStyle(
                              fontFamily: 'Barlow',
                              fontWeight: FontWeight.w500,
                              color: hasError
                                  ? AppColors.danger
                                  : (showFloating
                                        ? AppColors.textPrimary
                                        : hintColor),
                              fontSize: (showFloating ? 12 : 13).sp,
                              letterSpacing: 0.2,
                              height: 1.1,
                            ),
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ),

                    // INPUT ROW
                    AnimatedPadding(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      padding: EdgeInsets.only(
                        left: 14.w,
                        right: 14.w,
                        top: showFloating ? _inputDownShift : 0,
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: widget.controller,
                                focusNode: _focusNode,
                                readOnly: widget.readOnly,
                                obscureText: widget.obscureText,
                                maxLines: 1,
                                keyboardType: widget.keyboardType,
                                textInputAction: widget.textInputAction,
                                inputFormatters: widget.inputFormatters,
                                onChanged: widget.onChanged,
                                onSubmitted: widget.onSubmitted,
                                autocorrect: !widget.obscureText,
                                enableSuggestions: !widget.obscureText,
                                cursorColor: AppColors.textPrimary,
                                style: TextStyle(
                                  fontFamily: 'Barlow',
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary,
                                  height: 1.2,
                                ),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  isCollapsed:
                                      true, // cực quan trọng để không bị "độn" chiều cao
                                  filled: false,
                                  fillColor: Colors.transparent,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  disabledBorder: InputBorder.none,
                                  errorBorder: InputBorder.none,
                                  focusedErrorBorder: InputBorder.none,
                                  contentPadding: EdgeInsets
                                      .zero, // bỏ h-padding dọc để tránh lệch
                                ),
                              ),
                            ),
                            if (widget.trailingText != null) ...[
                              SizedBox(width: 12.w),
                              Text(
                                widget.trailingText!,
                                style: TextStyle(
                                  fontFamily: 'Barlow',
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w500,
                                  color: hintColor,
                                  height: 1.1,
                                ),
                              ),
                            ],
                            if (widget.suffix != null) ...[
                              SizedBox(width: 8.w),
                              widget.suffix!,
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ERROR TEXT
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              child: !hasError
                  ? const SizedBox(height: AppSpacing.s6)
                  : Padding(
                      key: ValueKey(widget.errorText),
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        widget.errorText!,
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 12.sp,
                          color: AppColors.danger,
                          height: 1.2,
                        ),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}
