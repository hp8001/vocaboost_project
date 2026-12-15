import 'package:flutter/material.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../vocabulary/domain/vocabulary.dart';
/// Mặt trước thẻ học (L04) / ôn tập (L05) — thuần hiển thị.
///
/// KHÔNG đọc provider; TTS nằm ở màn (truyền qua [onSpeak]).
class VocabCardFront extends StatelessWidget {
  const VocabCardFront({
    super.key,
    required this.vocab,
    required this.isSpeaking,
    required this.onSpeak,
  });

  final Vocabulary vocab;
  final bool isSpeaking;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      children: [
                        const SizedBox(height: 16),
                        Text(
                          vocab.word,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        _SpeakerButton(
                          playing: isSpeaking,
                          onTap: onSpeak,
                        ),
                      ],
                    ),
                    Text(
                      'Chạm để lật thẻ',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
class VocabCardBack extends StatelessWidget {
  const VocabCardBack({
    super.key,
    required this.vocab,
    required this.isSpeaking,
    required this.onSpeak,
  });

  final Vocabulary vocab;
  final bool isSpeaking;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(vocab.word, style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 4),
                        Text(
                          vocab.ipa,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _partOfSpeechLabel(vocab.partOfSpeech),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(vocab.meaning, style: theme.textTheme.bodyLarge),
                        const SizedBox(height: 16),
                        Container(height: 1, color: scheme.outlineVariant),
                        const SizedBox(height: 16),
                        Text(
                          vocab.exampleEn,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          vocab.exampleVi,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: _SpeakerButton(
                        playing: isSpeaking,
                        onTap: onSpeak,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
/// Hàng 4 nút đánh giá FSRS (Again/Hard/Good/Easy ↔ 1/2/3/4).
class RatingButtons extends StatelessWidget {
  const RatingButtons({super.key, required this.onRate});

  final ValueChanged<int> onRate;

  static const List<(String, int)> _options = [
    ('Học lại', 1),
    ('Khó', 2),
    ('Tốt', 3),
    ('Dễ', 4),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (label, rating) in _options) ...[
          if (rating > 1) const SizedBox(width: 8),
          Expanded(
            child: AppButton(
              label: label,
              variant: AppButtonVariant.outlined,
              horizontalPadding: 8,
              expanded: true,
              onPressed: () => onRate(rating),
            ),
          ),
        ],
      ],
    );
  }
}
class _SpeakerButton extends StatelessWidget {
  const _SpeakerButton({required this.playing, required this.onTap});

  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          child: Icon(
            Icons.volume_up_outlined,
            size: 24,
            color: playing ? scheme.primary : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
String _partOfSpeechLabel(String pos) => switch (pos) {
      'n' => 'danh từ',
      'v' => 'động từ',
      'adj' => 'tính từ',
      'adv' => 'trạng từ',
      _ => pos,
    };
