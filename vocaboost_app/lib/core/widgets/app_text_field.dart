import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Ô nhập VocaBoost theo CSS `.fld`:
/// - Khối cao 56, viền 1px `--ol`, bo 4.
/// - Focus → viền 2px `--pri`; error → viền 2px `--err`.
/// - Nhãn nổi gác lên viền (nền cùng màu surface, padding ngang 4),
///   đổi màu theo trạng thái (onv → pri → err).
/// - Icon cuối 24×24 tại phải 12; helper line bên dưới (lỗi = màu error).
/// - [obscureToggleEnabled] = true → tự render nút ẩn/hiện mật khẩu
///   (Icons.visibility / visibility_off) thay cho [trailingIcon].
/// - [showErrorState]/[showSuccess]: trạng thái vẽ (viền/nhãn/icon) cho
///   Điền từ L15 — chỉ vẽ, không thêm chữ phụ. Ưu tiên màu:
///   lỗi (errorText hoặc showErrorState) > thành công > focus > mặc định.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.focusNode,
    this.initialValue,
    this.hintText,
    this.errorText,
    this.helperText,
    this.obscureText = false,
    this.obscureToggleEnabled = false,
    this.enabled = true,
    this.readOnly = false,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
    this.trailingIcon,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.textCapitalization = TextCapitalization.none,
    this.showSuccess = false,
    this.showErrorState = false,
  });

  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? initialValue;
  final String? hintText;
  final String? errorText;
  final String? helperText;
  final bool obscureText;
  final bool obscureToggleEnabled;
  final bool enabled;
  final bool readOnly;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? trailingIcon;
  final bool autocorrect;
  final bool enableSuggestions;
  final TextCapitalization textCapitalization;
  final bool showSuccess;
  final bool showErrorState;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late FocusNode _focusNode;
  late TextEditingController _controller;
  late bool _obscureText;

  bool get _hasError => widget.errorText != null && widget.errorText!.isNotEmpty;
  bool get _hasHelper => widget.helperText != null && widget.helperText!.isNotEmpty;

  /// Trạng thái lỗi dùng để vẽ viền/nhãn/icon: errorText (hành vi cũ) HOẶC
  /// cờ showErrorState (chỉ vẽ, không thêm chữ phụ).
  bool get _isErrorVisual => _hasError || widget.showErrorState;

  /// Trạng thái đúng (xanh): chỉ kích hoạt khi KHÔNG ở trạng thái lỗi.
  bool get _isSuccessVisual => widget.showSuccess && !_isErrorVisual;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _controller = widget.controller ?? TextEditingController(text: widget.initialValue);
    _obscureText = widget.obscureText;
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    if (widget.focusNode == null) {
      _focusNode.dispose();
    }
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _onFocusChanged() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final focused = _focusNode.hasFocus && widget.enabled;
    final borderColor = _isErrorVisual
        ? scheme.error
        : (_isSuccessVisual
            ? scheme.success
            : (focused ? scheme.primary : scheme.outline));
    final borderWidth = _isErrorVisual || focused ? 2.0 : 1.0;
    final labelColor = _isErrorVisual
        ? scheme.error
        : (_isSuccessVisual
            ? scheme.success
            : (focused ? scheme.primary : scheme.onSurfaceVariant));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 56,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: borderColor, width: borderWidth),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                top: -9,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  color: scheme.surface,
                  child: Text(
                    widget.label,
                    style: textTheme.bodySmall?.copyWith(color: labelColor),
                  ),
                ),
              ),
              Positioned(
                left: 15,
                right: (widget.obscureToggleEnabled || widget.trailingIcon != null)
                    ? 48
                    : 12,
                top: 0,
                bottom: 0,
                child: Center(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    enabled: widget.enabled,
                    readOnly: widget.readOnly,
                    obscureText: widget.obscureToggleEnabled
                        ? _obscureText
                        : widget.obscureText,
                    keyboardType: widget.keyboardType,
                    textInputAction: widget.textInputAction,
                    autocorrect: widget.autocorrect,
                    enableSuggestions: widget.enableSuggestions,
                    textCapitalization: widget.textCapitalization,
                    onChanged: widget.onChanged,
                    onSubmitted: widget.onSubmitted,
                    style: textTheme.bodyLarge?.copyWith(color: scheme.onSurface),
                    decoration: InputDecoration.collapsed(
                      hintText: widget.hintText,
                      hintStyle: textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                    ).copyWith(
                      // Vô hiệu hóa MỌI viền của TextField bên trong để chỉ còn
                      // MỘT viền do Container ngoài vẽ (1px outline / 2px primary
                      // khi focus / 2px error / success). Nếu không, inputDecorationTheme
                      // toàn cục (app_theme.dart) sẽ lấp đầy các border null qua
                      // InputDecoration.applyDefaults → vẽ thêm viền thứ hai.
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
              if (widget.obscureToggleEnabled)
                Positioned(
                  right: 8,
                  top: 11,
                  child: SizedBox(
                    width: 32,
                    height: 32,
                    child: IconButton(
                      onPressed: () =>
                          setState(() => _obscureText = !_obscureText),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      iconSize: 24,
                      splashRadius: 16,
                      tooltip: _obscureText ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                      icon: Icon(
                        _obscureText ? Icons.visibility : Icons.visibility_off,
                        size: 24,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else if (widget.trailingIcon != null)
                Positioned(right: 12, top: 15, child: widget.trailingIcon!)
              else if (widget.showErrorState)
                Positioned(
                  right: 12,
                  top: 15,
                  child: Icon(
                    Icons.error_outline,
                    size: 24,
                    color: scheme.error,
                  ),
                )
              else if (_isSuccessVisual)
                Positioned(
                  right: 12,
                  top: 15,
                  child: Icon(
                    Icons.check_circle,
                    size: 24,
                    color: scheme.success,
                  ),
                ),
            ],
          ),
        ),
        if (_hasError || _hasHelper)
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 4),
            child: Text(
              _hasError ? widget.errorText! : widget.helperText!,
              style: textTheme.bodySmall?.copyWith(
                color: _hasError ? scheme.error : scheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}
