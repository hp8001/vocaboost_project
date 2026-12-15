import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/admin_constants.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../vocabulary/domain/topic.dart';
import '../../../vocabulary/domain/vocabulary.dart';
import '../../domain/admin_topic_repository.dart' show TopicNotFoundException;
import '../../domain/admin_vocab_repository.dart';
import '../../domain/part_of_speech_labels.dart';
import '../../domain/vocab_form_validator.dart';
import '../providers/admin_providers.dart';
import '../providers/admin_topic_providers.dart';
import '../providers/admin_vocab_providers.dart';

/// A03 form — Tạo/Sửa từ vựng.
///
/// [topicId] != null → tạo mới (route /create/:topicId); isActive mặc định
/// BẬT; dropdown chủ đề mở. [wordId] != null → sửa (route /edit/:wordId);
/// chủ đề chỉ hiển thị, không đổi được; có nút 'Xóa từ'.
class AdminVocabFormScreen extends ConsumerStatefulWidget {
  const AdminVocabFormScreen({super.key, this.topicId, this.wordId});

  final String? topicId;
  final String? wordId;

  bool get isCreate => wordId == null;

  @override
  ConsumerState<AdminVocabFormScreen> createState() =>
      _AdminVocabFormScreenState();
}

class _AdminVocabFormScreenState extends ConsumerState<AdminVocabFormScreen> {
  static const _timeoutMessage = 'Chưa nhận được xác nhận từ máy chủ. '
      'Hãy kiểm tra kết nối rồi tải lại danh sách.';

  final _wordCtrl = TextEditingController();
  final _meaningCtrl = TextEditingController();
  final _ipaCtrl = TextEditingController();
  final _exampleEnCtrl = TextEditingController();
  final _exampleViCtrl = TextEditingController();
  final _topicDisplayCtrl = TextEditingController();

  String? _topicId;
  String? _partOfSpeech;
  String? _cefrLevel;
  bool _isActive = true;
  Map<String, String> _errors = {};
  bool _saving = false;
  bool _loaded = false;
  bool _topicDisplaySet = false;
  Vocabulary? _existing;

  @override
  void initState() {
    super.initState();
    if (widget.isCreate) {
      _topicId = widget.topicId;
    }
  }

  @override
  void dispose() {
    _wordCtrl.dispose();
    _meaningCtrl.dispose();
    _ipaCtrl.dispose();
    _exampleEnCtrl.dispose();
    _exampleViCtrl.dispose();
    _topicDisplayCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: widget.isCreate ? 'Thêm từ vựng' : 'Sửa từ vựng',
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Quay lại',
                onPressed: _saving ? null : () => context.pop(),
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (widget.isCreate) return _buildForm();

    final vocabAsync = ref.watch(adminVocabByIdProvider(widget.wordId!));
    return vocabAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _VocabFormErrorView(
        message: 'Không thể tải từ vựng.',
        onRetry: () => ref.invalidate(adminVocabByIdProvider(widget.wordId!)),
      ),
      data: (vocab) {
        if (vocab == null) {
          return const _VocabFormCenteredMessage('Không tìm thấy từ vựng.');
        }
        if (!_loaded) {
          _loaded = true;
          _existing = vocab;
          _topicId = vocab.topicId;
          _wordCtrl.text = vocab.word;
          _meaningCtrl.text = vocab.meaning;
          _ipaCtrl.text = vocab.ipa;
          _exampleEnCtrl.text = vocab.exampleEn;
          _exampleViCtrl.text = vocab.exampleVi;
          // Giá trị loại từ / CEFR lạ → dropdown để trống, bắt buộc chọn lại.
          _partOfSpeech = partOfSpeechLabels.containsKey(vocab.partOfSpeech)
              ? vocab.partOfSpeech
              : null;
          _cefrLevel = cefrLevels.contains(vocab.cefrLevel)
              ? vocab.cefrLevel
              : null;
          _isActive = vocab.isActive;
        }
        return _buildForm();
      },
    );
  }

  Widget _buildForm() {
    final topics = ref.watch(adminTopicsProvider).value ?? const <Topic>[];

    if (!widget.isCreate && !_topicDisplaySet) {
      final name = _topicNameFrom(topics, _topicId);
      if (name.isNotEmpty) {
        _topicDisplaySet = true;
        _topicDisplayCtrl.text = name;
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Từ',
            controller: _wordCtrl,
            errorText: _errors['word'],
          ),
          const SizedBox(height: 20),
          AppTextField(
            label: 'Nghĩa',
            controller: _meaningCtrl,
            errorText: _errors['meaning'],
          ),
          const SizedBox(height: 20),
          AppTextField(
            label: 'Phiên âm',
            controller: _ipaCtrl,
            errorText: _errors['ipa'],
          ),
          const SizedBox(height: 20),
          AppTextField(
            label: 'Ví dụ tiếng Anh',
            controller: _exampleEnCtrl,
            errorText: _errors['exampleEn'],
          ),
          const SizedBox(height: 20),
          AppTextField(
            label: 'Ví dụ tiếng Việt',
            controller: _exampleViCtrl,
            errorText: _errors['exampleVi'],
          ),
          const SizedBox(height: 20),
          if (widget.isCreate)
            _buildTopicDropdown(topics)
          else
            AppTextField(
              label: 'Chủ đề',
              controller: _topicDisplayCtrl,
              readOnly: true,
            ),
          const SizedBox(height: 20),
          _buildPosDropdown(),
          const SizedBox(height: 20),
          _buildCefrDropdown(),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Hiển thị với học viên'),
            value: _isActive,
            onChanged: _saving ? null : (v) => setState(() => _isActive = v),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Hủy',
                  variant: AppButtonVariant.outlined,
                  expanded: true,
                  onPressed: _saving ? null : () => context.pop(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: _saving ? 'Đang lưu…' : 'Lưu',
                  expanded: true,
                  onPressed: _saving ? null : _save,
                ),
              ),
            ],
          ),
          if (!widget.isCreate) ...[
            const SizedBox(height: 16),
            // Form dùng Column(stretch) nên bọc Align để nút Xóa từ vẫn gọn
            // theo nội dung (không bị kéo giãn lấp đầy bề ngang khung cha).
            Align(
              alignment: Alignment.center,
              child: AppButton(
                label: 'Xóa từ',
                variant: AppButtonVariant.danger,
                onPressed: _saving ? null : _delete,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _topicNameFrom(List<Topic> topics, String? id) {
    if (id == null) return '';
    for (final t in topics) {
      if (t.id == id) return t.nameVi;
    }
    return '';
  }

  Widget _buildTopicDropdown(List<Topic> topics) {
    final hasSelected =
        _topicId != null && topics.any((t) => t.id == _topicId);
    return DropdownButtonFormField<String>(
      initialValue: hasSelected ? _topicId : null,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Chủ đề',
        border: const OutlineInputBorder(),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      items: [
        for (final t in topics)
          DropdownMenuItem(
            value: t.id,
            child: Text(t.nameVi, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: _saving ? null : (v) => setState(() => _topicId = v),
    );
  }

  Widget _buildPosDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _partOfSpeech,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Loại từ',
        border: const OutlineInputBorder(),
        errorText: _errors['partOfSpeech'],
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      items: [
        for (final entry in partOfSpeechLabels.entries)
          DropdownMenuItem(value: entry.key, child: Text(entry.value)),
      ],
      onChanged: _saving ? null : (v) => setState(() => _partOfSpeech = v),
    );
  }

  Widget _buildCefrDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _cefrLevel,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Mức CEFR',
        border: const OutlineInputBorder(),
        errorText: _errors['cefrLevel'],
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      items: [
        for (final level in cefrLevels)
          DropdownMenuItem(value: level, child: Text(level)),
      ],
      onChanged: _saving ? null : (v) => setState(() => _cefrLevel = v),
    );
  }

  Future<void> _save() async {
    final word = _wordCtrl.text.trim();
    final meaning = _meaningCtrl.text.trim();
    final ipa = _ipaCtrl.text.trim();
    final exampleEn = _exampleEnCtrl.text.trim();
    final exampleVi = _exampleViCtrl.text.trim();

    final errors = validateVocabForm(
      word: word,
      meaning: meaning,
      ipa: ipa,
      exampleEn: exampleEn,
      exampleVi: exampleVi,
      partOfSpeech: _partOfSpeech ?? '',
      cefrLevel: _cefrLevel ?? '',
    );
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }

    final topicId = _topicId;
    if (topicId == null) {
      // Không có chủ đề (vd. route create có topicId lạ không chọn được).
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Chủ đề không tồn tại.')));
      return;
    }

    setState(() {
      _saving = true;
      _errors = {};
    });

    try {
      final repo = ref.read(adminVocabRepositoryProvider);
      if (widget.isCreate) {
        await repo
            .createVocabulary(
              word: word,
              meaning: meaning,
              ipa: ipa,
              exampleEn: exampleEn,
              exampleVi: exampleVi,
              topicId: topicId,
              partOfSpeech: _partOfSpeech!,
              cefrLevel: _cefrLevel!,
              isActive: _isActive,
            )
            .timeout(AdminConstants.writeTimeout);
      } else {
        final existing = _existing!;
        await repo
            .updateVocabulary(
              Vocabulary(
                id: existing.id,
                word: word,
                meaning: meaning,
                ipa: ipa,
                exampleEn: exampleEn,
                exampleVi: exampleVi,
                topicId: existing.topicId,
                partOfSpeech: _partOfSpeech!,
                cefrLevel: _cefrLevel!,
                isActive: _isActive,
              ),
            )
            .timeout(AdminConstants.writeTimeout);
      }
      if (!mounted) return;
      ref.invalidate(adminVocabProvider);
      ref.invalidate(adminTopicsProvider);
      ref.invalidate(adminOverviewProvider);
      ref.invalidate(adminVocabByIdProvider(widget.isCreate ? '' : _existing!.id));
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Đã lưu.')));
      context.pop();
    } on TopicNotFoundException {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Chủ đề không tồn tại.')));
    } on VocabularyNotFoundException {
      if (!mounted) return;
      setState(() => _saving = false);
      ref.invalidate(adminVocabProvider);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Từ vựng không còn tồn tại.')));
    } on TimeoutException {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(_timeoutMessage)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Không thể lưu. Vui lòng thử lại.')));
    }
  }

  Future<void> _delete() async {
    final existing = _existing;
    if (existing == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa từ vựng?'),
        content: Text(
          'Từ "${existing.word}" sẽ bị xóa vĩnh viễn và không thể hoàn tác. '
          'Nếu chỉ muốn tạm gỡ, hãy dùng công tắc '
          '"Hiển thị với học viên".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(adminVocabRepositoryProvider)
          .deleteVocabulary(existing.id)
          .timeout(AdminConstants.writeTimeout);
      if (!mounted) return;
      ref.invalidate(adminVocabProvider);
      ref.invalidate(adminTopicsProvider);
      ref.invalidate(adminOverviewProvider);
      ref.invalidate(adminVocabByIdProvider(existing.id));
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Đã xóa.')));
      context.pop();
    } on VocabularyNotFoundException {
      if (!mounted) return;
      setState(() => _saving = false);
      ref.invalidate(adminVocabProvider);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Từ vựng không còn tồn tại.')));
    } on TimeoutException {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(_timeoutMessage)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Không thể xóa. Vui lòng thử lại.')));
    }
  }
}

class _VocabFormCenteredMessage extends StatelessWidget {
  const _VocabFormCenteredMessage(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _VocabFormErrorView extends StatelessWidget {
  const _VocabFormErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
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
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}



