import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/admin_constants.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../vocabulary/domain/topic.dart';
import '../../domain/admin_topic_repository.dart';
import '../../domain/next_topic_order.dart';
import '../../domain/slugify_topic_id.dart';
import '../../domain/topic_form_validator.dart';
import '../providers/admin_topic_providers.dart';

/// A04 form — Tạo/Sửa chủ đề.
///
/// [topicId] == null → tạo mới (isActive mặc định TẮT, totalWords = 0,
/// thứ tự gợi ý = nextTopicOrder, fallback topicMinOrder khi chưa tải).
/// Ngược lại → sửa (id/totalWords không đổi; slug không kiểm tra).
class AdminTopicFormScreen extends ConsumerStatefulWidget {
  const AdminTopicFormScreen({super.key, this.topicId});

  final String? topicId;

  bool get isCreate => topicId == null;

  @override
  ConsumerState<AdminTopicFormScreen> createState() =>
      _AdminTopicFormScreenState();
}

class _AdminTopicFormScreenState extends ConsumerState<AdminTopicFormScreen> {
  final _nameViCtrl = TextEditingController();
  final _nameEnCtrl = TextEditingController();
  final _orderCtrl = TextEditingController();

  String _icon = AdminConstants.topicEmojis.first;
  bool _isActive = false;
  Map<String, String> _errors = {};
  bool _saving = false;
  bool _loaded = false;
  Topic? _existing;
  bool _orderEdited = false;

  @override
  void initState() {
    super.initState();
    _orderCtrl.text = '${AdminConstants.topicMinOrder}';
  }

  @override
  void dispose() {
    _nameViCtrl.dispose();
    _nameEnCtrl.dispose();
    _orderCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: widget.isCreate ? 'Thêm chủ đề' : 'Sửa chủ đề',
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
    if (widget.isCreate) {
      // Gợi ý thứ tự: khi danh sách đã tải và user chưa tự sửa thứ tự.
      final topicsAsync = ref.watch(adminTopicsProvider);
      if (topicsAsync.hasValue &&
          !_orderEdited &&
          _orderCtrl.text == '${AdminConstants.topicMinOrder}') {
        final suggested = nextTopicOrder(topicsAsync.value!);
        if (_orderCtrl.text != '$suggested') {
          _orderCtrl.text = '$suggested';
        }
      }
      return _buildForm();
    }

    final topicAsync = ref.watch(adminTopicByIdProvider(widget.topicId!));
    return topicAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _FormErrorView(
        message: 'Không thể tải chủ đề.',
        onRetry: () =>
            ref.invalidate(adminTopicByIdProvider(widget.topicId!)),
      ),
      data: (topic) {
        if (topic == null) {
          return const _FormCenteredMessage('Không tìm thấy chủ đề.');
        }
        if (!_loaded) {
          _loaded = true;
          _existing = topic;
          _nameViCtrl.text = topic.nameVi;
          _nameEnCtrl.text = topic.nameEn;
          _orderCtrl.text = '${topic.order}';
          _icon = topic.icon;
          _isActive = topic.isActive;
        }
        return _buildForm();
      },
    );
  }

  Widget _buildForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Tên tiếng Việt',
            controller: _nameViCtrl,
            errorText: _errors['nameVi'],
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: 20),
          AppTextField(
            label: 'Tên tiếng Anh',
            controller: _nameEnCtrl,
            errorText: _errors['nameEn'],
            helperText: widget.isCreate
                ? 'Mã chủ đề tự sinh từ tên này.'
                : null,
          ),
          const SizedBox(height: 20),
          _EmojiPickerField(icon: _icon, onTap: _pickEmoji),
          const SizedBox(height: 20),
          AppTextField(
            label: 'Thứ tự hiển thị',
            controller: _orderCtrl,
            keyboardType: TextInputType.number,
            errorText: _errors['order'],
            onChanged: (_) => _orderEdited = true,
          ),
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
        ],
      ),
    );
  }

  Future<void> _pickEmoji() async {
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chọn biểu tượng'),
        content: SizedBox(
          width: double.maxFinite,
          child: GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              for (final emoji in AdminConstants.topicEmojis)
                InkWell(
                  onTap: () => Navigator.of(context).pop(emoji),
                  borderRadius: BorderRadius.circular(12),
                  child: Center(
                    child: Text(emoji, style: const TextStyle(fontSize: 28)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (selected != null && mounted) {
      setState(() => _icon = selected);
    }
  }

  Future<void> _save() async {
    final nameVi = _nameViCtrl.text.trim();
    final nameEn = _nameEnCtrl.text.trim();
    final orderInput = _orderCtrl.text.trim();

    final errors = validateTopicForm(
      nameVi: nameVi,
      nameEn: nameEn,
      orderInput: orderInput,
      isCreate: widget.isCreate,
    );
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    final order = int.parse(orderInput);

    final Topic topic;
    if (widget.isCreate) {
      final slug = slugifyTopicId(nameEn);
      topic = Topic(
        id: slug,
        nameVi: nameVi,
        nameEn: nameEn,
        icon: _icon,
        totalWords: 0,
        order: order,
        isActive: _isActive,
      );
    } else {
      final existing = _existing!;
      topic = Topic(
        id: existing.id,
        nameVi: nameVi,
        nameEn: nameEn,
        icon: _icon,
        totalWords: existing.totalWords,
        order: order,
        isActive: _isActive,
      );
    }

    setState(() {
      _saving = true;
      _errors = {};
    });

    try {
      final repo = ref.read(adminTopicRepositoryProvider);
      if (widget.isCreate) {
        await repo.createTopic(topic).timeout(AdminConstants.writeTimeout);
      } else {
        await repo.updateTopic(topic).timeout(AdminConstants.writeTimeout);
      }
      if (!mounted) return;
      ref.invalidate(adminTopicsProvider);
      ref.invalidate(adminTopicByIdProvider(topic.id));
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Đã lưu.')));
      context.pop();
    } on TopicSlugExistsException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Mã chủ đề "${e.slug}" đã tồn tại. Hãy đổi tên tiếng Anh.',
            ),
          ),
        );
    } on TimeoutException {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Chưa nhận được xác nhận từ máy chủ. Hãy kiểm tra kết nối rồi tải lại danh sách.',
            ),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Không thể lưu. Vui lòng thử lại.')),
        );
    }
  }
}

class _EmojiPickerField extends StatelessWidget {
  const _EmojiPickerField({required this.icon, required this.onTap});

  final String icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(icon, style: const TextStyle(fontSize: 24)),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: AppButton(
            label: 'Chọn biểu tượng',
            variant: AppButtonVariant.outlined,
            onPressed: onTap,
          ),
        ),
      ],
    );
  }
}

class _FormCenteredMessage extends StatelessWidget {
  const _FormCenteredMessage(this.message);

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

class _FormErrorView extends StatelessWidget {
  const _FormErrorView({required this.message, required this.onRetry});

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


