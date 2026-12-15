import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../domain/offline_data_policy.dart';
import '../../domain/vocabulary.dart';
import '../providers/vocabulary_providers.dart';
import '../../../learning/presentation/providers/learning_providers.dart';

/// Chi tiết từ vựng — mẫu mặt sau thẻ L04: từ, IPA, từ loại, nghĩa,
/// ví dụ song ngữ, nút nghe (flutter_tts en-US).
///
/// TTS khởi tạo an toàn (lười, trong initState) và dừng khi rời màn hình.
class VocabDetailScreen extends ConsumerStatefulWidget {
  const VocabDetailScreen({
    super.key,
    required this.topicId,
    required this.wordId,
    this.vocabulary,
  });

  final String topicId;
  final String wordId;

  /// Truyền từ màn danh sách (tránh chờ query). null khi vào thẳng bằng
  /// deep-link → fallback qua [vocabularyByIdProvider].
  final Vocabulary? vocabulary;

  @override
  ConsumerState<VocabDetailScreen> createState() => _VocabDetailScreenState();
}

class _VocabDetailScreenState extends ConsumerState<VocabDetailScreen> {
  late final TtsService _tts;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    // Cất reference một lần: tránh dùng ref trong dispose (Riverpod 3.5
    // cấm dùng ref khi widget đã/đang unmount).
    _tts = ref.read(ttsServiceProvider);
    _tts.onCompleted(() {
      if (mounted) setState(() => _playing = false);
    });
    _tts.onError((_) {
      if (mounted) setState(() => _playing = false);
    });
    unawaited(_tts.initialize());
  }

  @override
  void dispose() {
    unawaited(_tts.stop());
    super.dispose();
  }

  Future<void> _toggleSpeak(Vocabulary vocabulary) async {
    if (_playing) {
      await _tts.stop();
      if (mounted) setState(() => _playing = false);
    } else {
      await _tts.speak(vocabulary.word);
      if (mounted) setState(() => _playing = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final topicAsync = ref.watch(topicByIdProvider(widget.topicId));
    final vocabAsync = ref.watch(vocabularyByIdProvider(widget.wordId));
    final progressAsync = ref.watch(progressByTopicProvider(widget.topicId));

    final title = topicAsync.value?.nameVi ?? 'Từ vựng';
    final vocabulary = widget.vocabulary ?? vocabAsync.value;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: title,
              leading: IconButton(
                tooltip: 'Quay lại',
                icon: const Icon(Icons.arrow_back),
                color: scheme.onSurfaceVariant,
                onPressed: () => context.pop(),
              ),
            ),
            Expanded(
              child: vocabulary != null
                  ? ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _VocabularyCard(
                          vocabulary: vocabulary,
                          playing: _playing,
                          onSpeak: () => _toggleSpeak(vocabulary),
                        ),
                        if (progressAsync.hasValue &&
                            progressAsync.value?[widget.wordId] == null) ...[
                          const SizedBox(height: 16),
                          AppButton(
                            label: 'Học từ này',
                            expanded: true,
                            onPressed: () => context.push(
                              '/learn/${widget.topicId}/word/${widget.wordId}',
                            ),
                          ),
                        ],
                        // P10-3: dòng 'Hạn ôn' hiện ở DƯỚI CÙNG nội dung cho MỌI
                        // từ ĐÃ có tiến độ; từ mới/đang tải/lỗi → không hiện,
                        // không crash.
                        if (progressAsync.hasValue &&
                            progressAsync.value?[widget.wordId] != null) ...[
                          const SizedBox(height: 16),
                          AppButton(
                            label: 'Luyện phát âm',
                            expanded: true,
                            onPressed: () => context.push(
                              '/pronunciation/word/${widget.wordId}',
                            ),
                          ),
                          const SizedBox(height: 16),
                          _DueDateRow(
                            date: progressAsync
                                .value![widget.wordId]!
                                .nextReviewDate,
                          ),
                        ],
                      ],
                    )
                  : vocabAsync.when(
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (error, stackTrace) => _ErrorView(
                        message: error is OfflineDataUnavailableException
                            ? 'Chưa có dữ liệu offline. Hãy kết nối mạng để tải.'
                            : 'Không thể tải chi tiết từ.',
                        onRetry: () => ref.invalidate(
                          vocabularyByIdProvider(widget.wordId),
                        ),
                      ),
                      data: (_) => const _EmptyView(),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VocabularyCard extends StatelessWidget {
  const _VocabularyCard({
    required this.vocabulary,
    required this.playing,
    required this.onSpeak,
  });

  final Vocabulary vocabulary;
  final bool playing;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(vocabulary.word, style: textTheme.headlineSmall),
          const SizedBox(height: 12),
          Text(
            vocabulary.ipa,
            style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            _partOfSpeechLabel(vocabulary.partOfSpeech),
            style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(vocabulary.meaning, style: textTheme.bodyLarge),
          const SizedBox(height: 24),
          Container(height: 1, color: scheme.outlineVariant),
          const SizedBox(height: 24),
          Text(
            vocabulary.exampleEn,
            style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Text(
            vocabulary.exampleVi,
            style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          _SpeakerButton(playing: playing, onTap: onSpeak),
        ],
      ),
    );
  }

  /// Ánh xạ mã từ loại trong schema (n/v/adj/adv) sang tiếng Việt.
  static String _partOfSpeechLabel(String pos) => switch (pos) {
        'n' => 'danh từ',
        'v' => 'động từ',
        'adj' => 'tính từ',
        'adv' => 'trạng từ',
        _ => pos,
      };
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

/// Dòng 'Hạn ôn: dd/MM/yyyy' (UTC+7) ở cuối nội dung màn chi tiết từ —
/// hiện cho từ đã có tiến độ (P10-3).
class _DueDateRow extends StatelessWidget {
  const _DueDateRow({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      'Hạn ôn: ${formatVietnamDate(date)}',
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            AppButton(
              label: 'Thử lại',
              variant: AppButtonVariant.outlined,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Text(
        'Từ này không tồn tại.',
        style: theme.textTheme.bodyMedium
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

