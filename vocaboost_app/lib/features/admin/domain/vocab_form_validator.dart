import '../../../core/constants/admin_constants.dart';
import 'part_of_speech_labels.dart';

/// Validate form từ vựng (A03) — trả map lỗi theo trường (key: `word`,
/// `meaning`, `ipa`, `exampleEn`, `exampleVi`, `partOfSpeech`, `cefrLevel`).
///
/// Cả 5 trường văn bản bắt buộc (trim) và giới hạn độ dài theo AdminConstants.
/// Loại từ / CEFR phải thuộc bảng hợp lệ (giá trị lạ → lỗi → dropdown trống,
/// bắt buộc chọn lại). Không phân biệt chế độ tạo/sửa.
Map<String, String> validateVocabForm({
  required String word,
  required String meaning,
  required String ipa,
  required String exampleEn,
  required String exampleVi,
  required String partOfSpeech,
  required String cefrLevel,
}) {
  final errors = <String, String>{};
  _checkRequired(errors, 'word', word, AdminConstants.vocabWordMaxLength, 'từ');
  _checkRequired(
      errors, 'meaning', meaning, AdminConstants.vocabMeaningMaxLength, 'nghĩa');
  _checkRequired(
      errors, 'ipa', ipa, AdminConstants.vocabIpaMaxLength, 'phiên âm');
  _checkRequired(errors, 'exampleEn', exampleEn,
      AdminConstants.vocabExampleMaxLength, 'ví dụ tiếng Anh');
  _checkRequired(errors, 'exampleVi', exampleVi,
      AdminConstants.vocabExampleMaxLength, 'ví dụ tiếng Việt');

  if (!partOfSpeechLabels.containsKey(partOfSpeech)) {
    errors['partOfSpeech'] = 'Vui lòng chọn loại từ.';
  }
  if (!cefrLevels.contains(cefrLevel)) {
    errors['cefrLevel'] = 'Vui lòng chọn mức CEFR.';
  }
  return errors;
}

void _checkRequired(
  Map<String, String> errors,
  String field,
  String value,
  int maxLength,
  String label,
) {
  final v = value.trim();
  if (v.isEmpty) {
    errors[field] = 'Vui lòng nhập $label.';
  } else if (v.length > maxLength) {
    errors[field] = '$label không được quá $maxLength ký tự.';
  }
}
