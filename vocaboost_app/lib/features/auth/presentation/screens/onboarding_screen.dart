import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/asset_paths.dart';
import '../../../../core/widgets/app_button.dart';
import '../providers/auth_providers.dart';

class _OnboardingSlide {
  const _OnboardingSlide({required this.imagePath, required this.title, required this.body});

  final String imagePath;
  final String title;
  final String body;
}

const _slides = <_OnboardingSlide>[
  _OnboardingSlide(
    imagePath: AssetPaths.onboarding1,
    title: 'Học từ mới mỗi ngày',
    body: 'Mỗi chủ đề có từ vựng kèm phiên âm, ví dụ và phát âm mẫu để bạn học nhanh và nhớ rõ.',
  ),
  _OnboardingSlide(
    imagePath: AssetPaths.onboarding2,
    title: 'Ôn đúng lúc sắp quên',
    body: 'VocaBoost tính ngày ôn tiếp theo cho từng từ, nên bạn chỉ ôn những từ thật sự cần.',
  ),
  _OnboardingSlide(
    imagePath: AssetPaths.onboarding3,
    title: 'Luyện phát âm, nhận điểm ngay',
    body: 'Đọc to từ vựng vào micro và xem điểm cùng gợi ý sửa lỗi sau mỗi lần thử.',
  ),
];

/// L11 Onboarding — 3 slide, chỉ hiện lần đầu (lưu shared_preferences).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _next() {
    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  Future<void> _finish() =>
      ref.read(onboardingSeenProvider.notifier).markSeen();

  @override
  Widget build(BuildContext context) {
    final isLast = _currentPage == _slides.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: isLast
                      ? const SizedBox.shrink()
                      : AppButton(
                          variant: AppButtonVariant.text,
                          label: 'Bỏ qua',
                          onPressed: _finish,
                        ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (index) => setState(() => _currentPage = index),
                itemBuilder: (context, index) => _buildSlide(
                  context,
                  index,
                  isLast: index == _slides.length - 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlide(BuildContext context, int index, {required bool isLast}) {
    final theme = Theme.of(context);
    final slide = _slides[index];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          // Các khoảng trống linh hoạt (Expanded) thay cho padding cố định:
          // vừa khớp bố cục trên màn ~800px, vừa co giãn trên màn ngắn
          // mà không bị overflow (yêu cầu: giãn nội dung, không đổi tỉ lệ).
          const Expanded(child: SizedBox.shrink()),
          Flexible(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Khung luôn vuông theo chiều cao khả dụng (tối đa 280):
                // ảnh gốc 840x840 vào khung vuông với BoxFit.cover hiện đủ,
                // không bị cắt cạnh như khi ép thấp riêng chiều cao.
                final side = constraints.maxHeight > 280
                    ? 280.0
                    : constraints.maxHeight;
                return Center(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: SizedBox(
                      width: side,
                      height: side,
                      child: Image.asset(
                        slide.imagePath,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 32),
          Text(slide.title, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Text(
            slide.body,
            style: theme.textTheme.bodyLarge
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const Expanded(child: SizedBox.shrink()),
          _DotsIndicator(count: _slides.length, current: index),
          const SizedBox(height: 24),
          AppButton(
            label: isLast ? 'Bắt đầu' : 'Tiếp tục',
            expanded: true,
            onPressed: isLast ? _finish : _next,
          ),
          const Expanded(child: SizedBox.shrink()),
        ],
      ),
    );
  }
}

class _DotsIndicator extends StatelessWidget {
  const _DotsIndicator({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: i == current ? 24 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == current ? scheme.primary : scheme.outlineVariant,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ],
    );
  }
}