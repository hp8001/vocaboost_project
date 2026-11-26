// P-SIM — Mô phỏng FSRS: so sánh chính sách rating (Hard vs Good) và quy tắc isWeak.
//
// Script thuần Dart (không Flutter/Firebase). Dùng ĐÚNG FsrsService /
// WordProgressMapper / WordProgressClassifier của app — KHÔNG tự viết công thức
// FSRS và KHÔNG sửa bất kỳ file nào trong lib/ hay test/.
//
// Chạy (cwd = vocaboost_app):
//   dart run --enable-asserts tool/simulate_fsrs_policies.dart [đường-dẫn-CSV]
//
// Không truyền đường dẫn → CSV mặc định: build/fsrs_sim/fsrs_policies_sim.csv

import 'dart:io';

import 'package:vocaboost_app/core/constants/learning_constants.dart';
import 'package:vocaboost_app/core/constants/quiz_constants.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress_mapper.dart';
import 'package:vocaboost_app/features/learning/domain/word_progress_status.dart';

const String _wordId = 'sim_word_001';
const String _topicId = 'sim_topic_001';
final DateTime _firstLearn = DateTime.utc(2026, 1, 5, 8, 0);
final DateTime _windowEnd = _firstLearn.add(const Duration(days: 90));
const int _safetyCap = 200;

/// Chính sách ánh xạ đúng/sai → rating.
enum PolicyKind { p1, p2, p3 }

/// Người học giả lập (kịch bản đúng/sai cố định, chu kỳ 5 lần ôn).
enum LearnerKind { alwaysCorrect, p80, p60 }

/// Kiểu thời điểm ôn.
enum TimingKind { onTime, lateOneDay }

/// Kiểu trộn loại câu hỏi trong các lần ôn.
enum MixKind { mcOnly, mcFill, mcReview }

enum _QuestionKind { multipleChoice, fillBlank, review }

const Map<PolicyKind, String> _policyName = {
  PolicyKind.p1: 'P1',
  PolicyKind.p2: 'P2',
  PolicyKind.p3: 'P3',
};

const Map<LearnerKind, String> _learnerName = {
  LearnerKind.alwaysCorrect: 'Luôn đúng',
  LearnerKind.p80: '80% đúng',
  LearnerKind.p60: '60% đúng',
};

const Map<TimingKind, String> _timingName = {
  TimingKind.onTime: 'Đúng hạn',
  TimingKind.lateOneDay: 'Trễ 1 ngày',
};

const Map<MixKind, String> _mixName = {
  MixKind.mcOnly: '100% MC',
  MixKind.mcFill: 'MC/Điền',
  MixKind.mcReview: 'MC/Ôn tập',
};

String _policyLabel(PolicyKind p) => switch (p) {
      PolicyKind.p1 => 'P1: MC đúng→Hard(2); Fill/Ôn tập đúng→Good(3); sai→Again(1)',
      PolicyKind.p2 => 'P2: mọi câu đúng→Good(3); sai→Again(1)',
      PolicyKind.p3 => 'P3: ánh xạ như P1; báo thêm isWeak giả định (thật VÀ từng có ≥1 lần sai)',
    };

String _learnerLabel(LearnerKind l) => switch (l) {
      LearnerKind.alwaysCorrect => 'Luôn đúng (0 lần sai)',
      LearnerKind.p80 => '80% đúng — sai khi i%5==4',
      LearnerKind.p60 => '60% đúng — sai khi i%5 ∈ {3, 0}',
    };

/// Giá trị lịch sử của chính sách P1/P3 trước P-RATE (MC đúng → 2),
/// KHÔNG đổi theo QuizConstants (sau P-RATE mcCorrectRating = 3) — để
/// hành vi lịch sử của mô phỏng giữ nguyên khi so CSV.
const int _mcHardHistoricalRating = 2;

/// Rating của câu Trắc nghiệm ĐÚNG theo chính sách.
int _mcCorrectRating(PolicyKind p) => switch (p) {
      PolicyKind.p1 => _mcHardHistoricalRating, // 2 (lịch sử trước P-RATE)
      PolicyKind.p2 => QuizConstants.fillListenCorrectRating, // 3
      PolicyKind.p3 => _mcHardHistoricalRating, // 2 (lịch sử trước P-RATE)
    };

_QuestionKind _questionKind(MixKind mix, int i) {
  switch (mix) {
    case MixKind.mcOnly:
      return _QuestionKind.multipleChoice;
    case MixKind.mcFill:
      return i.isOdd ? _QuestionKind.multipleChoice : _QuestionKind.fillBlank;
    case MixKind.mcReview:
      return i.isOdd ? _QuestionKind.multipleChoice : _QuestionKind.review;
  }
}

bool _isWrong(LearnerKind learner, int i) {
  switch (learner) {
    case LearnerKind.alwaysCorrect:
      return false;
    case LearnerKind.p80:
      return i % 5 == 4;
    case LearnerKind.p60:
      return i % 5 == 3 || i % 5 == 0;
  }
}

int _ratingFor({
  required bool correct,
  required int mcCorrectRating,
  required _QuestionKind question,
}) {
  if (!correct) return QuizConstants.wrongRating; // 1
  return switch (question) {
        _QuestionKind.multipleChoice => mcCorrectRating,
        _QuestionKind.fillBlank || _QuestionKind.review =>
          QuizConstants.fillListenCorrectRating, // 3
      };
}

DateTime _nextReviewTime(TimingKind timing, WordProgress progress) =>
    timing == TimingKind.onTime
        ? progress.nextReviewDate
        : progress.nextReviewDate.add(const Duration(days: 1));

class _Step {
  const _Step({
    required this.seq,
    required this.stepIndex,
    required this.kind,
    required this.timeUtc,
    required this.dayOffset,
    required this.correct,
    required this.rating,
    required this.state,
    required this.stability,
    required this.difficulty,
    required this.nextIntervalDays,
    required this.totalReviews,
    required this.correctReviews,
    required this.isWeakReal,
    required this.isWeakP3,
    required this.mastered,
  });

  final int seq; // 0 = lần học đầu; ≥1 = lần ôn
  final int stepIndex; // số thứ tự lần ôn (tính từ 1); 0 với lần học đầu
  final String kind; // 'firstLearn' | 'review'
  final DateTime timeUtc;
  final int dayOffset; // số ngày kể từ lần học đầu
  final bool correct;
  final int rating;
  final String state;
  final double stability;
  final double difficulty;
  final int nextIntervalDays; // ngày tới lần ôn kế tiếp (tính từ thời điểm ôn này)
  final int totalReviews;
  final int correctReviews;
  final bool isWeakReal;
  final bool isWeakP3;
  final bool mastered;
}

class _Combo {
  _Combo({
    required this.policy,
    required this.learner,
    required this.timing,
    required this.mix,
    required this.steps,
  }) : assert(steps.length >= 2, 'Phải có lần học đầu + ít nhất 1 lần ôn');

  final PolicyKind policy;
  final LearnerKind learner;
  final TimingKind timing;
  final MixKind mix;
  final List<_Step> steps; // [0] = lần học đầu

  List<_Step> get reviews => steps.skip(1).toList();
  int get reviewCount => reviews.length;
  _Step get last => reviews.last;

  int? get firstMasteredIndex {
    for (final s in reviews) {
      if (s.mastered) return s.stepIndex;
    }
    return null;
  }

  int? get firstMasteredDay {
    for (final s in reviews) {
      if (s.mastered) return s.dayOffset;
    }
    return null;
  }

  bool get masteredAtEnd => reviews.last.mastered;
  bool get weakRealEver => reviews.any((s) => s.isWeakReal);
  bool get weakP3Ever => reviews.any((s) => s.isWeakP3);

  int? get firstWeakRealIndex {
    for (final s in reviews) {
      if (s.isWeakReal) return s.stepIndex;
    }
    return null;
  }

  double get pctWeakReal =>
      reviews.where((s) => s.isWeakReal).length * 100.0 / reviews.length;
  double get pctWeakP3 =>
      reviews.where((s) => s.isWeakP3).length * 100.0 / reviews.length;

  String get shortLabel =>
      '[${_policyName[policy]} | ${_learnerName[learner]} | '
      '${_timingName[timing]} | ${_mixName[mix]}]';
}

_Step _stepFrom({
  required int seq,
  required int stepIndex,
  required String kind,
  required DateTime time,
  required bool correct,
  required int rating,
  required WordProgress progress,
  required bool weakP3,
  required bool mastered,
}) {
  final intervalDays = progress.nextReviewDate.difference(time).inDays;
  return _Step(
    seq: seq,
    stepIndex: stepIndex,
    kind: kind,
    timeUtc: time.toUtc(),
    dayOffset: time.difference(_firstLearn).inDays,
    correct: correct,
    rating: rating,
    state: progress.state,
    stability: progress.stability,
    difficulty: progress.difficulty,
    nextIntervalDays: intervalDays,
    totalReviews: progress.totalReviews,
    correctReviews: progress.correctReviews,
    isWeakReal: progress.isWeak,
    isWeakP3: weakP3,
    mastered: mastered,
  );
}

/// Mô phỏng 1 tổ hợp trên cửa sổ 90 ngày. Dừng khi thời điểm ôn kế tiếp vượt
/// ngày 90; trần an toàn [_safetyCap] vòng.
_Combo _simulate(
  PolicyKind policy,
  LearnerKind learner,
  TimingKind timing,
  MixKind mix,
) {
  final mcR = _mcCorrectRating(policy);
  final steps = <_Step>[];

  // Lần học đầu: từ mới (existing = null), luôn Good(3).
  final first = WordProgressMapper.applyReview(
    null,
    wordId: _wordId,
    topicId: _topicId,
    rating: 3,
    now: _firstLearn,
  );
  steps.add(_stepFrom(
    seq: 0,
    stepIndex: 0,
    kind: 'firstLearn',
    time: _firstLearn,
    correct: true,
    rating: 3,
    progress: first,
    weakP3: false,
    mastered: false,
  ));

  var progress = first;
  var everWrong = false;
  var i = 0;
  var nextTime = _nextReviewTime(timing, progress);
  while (i < _safetyCap && !nextTime.isAfter(_windowEnd)) {
    i++;
    final prevStability = progress.stability;
    final correct = !_isWrong(learner, i);
    final question = _questionKind(mix, i);
    if (!correct) everWrong = true;
    final rating = _ratingFor(
      correct: correct,
      mcCorrectRating: mcR,
      question: question,
    );

    progress = WordProgressMapper.applyReview(
      progress,
      wordId: _wordId,
      topicId: _topicId,
      rating: rating,
      now: nextTime,
    );

    // — Bất biến tự kiểm tra (chạy với --enable-asserts) —
    assert(
      progress.stability > 0,
      'Lần ôn $i: stability phải > 0 (got ${progress.stability})',
    );
    assert(
      progress.lastReviewDate != null &&
          progress.nextReviewDate.isAfter(progress.lastReviewDate!),
      'Lần ôn $i: nextReviewDate phải sau lastReviewDate',
    );
    assert(() {
      if (rating == 1) return progress.stability <= prevStability + 1e-9;
      return true;
    }(), 'Lần ôn $i: rating Again không được làm tăng stability '
        '($prevStability -> ${progress.stability})');

    final weakReal = progress.isWeak;
    final weakP3 = weakReal && everWrong;
    final mastered =
        WordProgressClassifier.classify(progress) == WordProgressStatus.mastered;

    steps.add(_stepFrom(
      seq: i,
      stepIndex: i,
      kind: 'review',
      time: nextTime,
      correct: correct,
      rating: rating,
      progress: progress,
      weakP3: weakP3,
      mastered: mastered,
    ));
    nextTime = _nextReviewTime(timing, progress);
  }
  return _Combo(
    policy: policy,
    learner: learner,
    timing: timing,
    mix: mix,
    steps: steps,
  );
}

List<_Combo> _runAll() {
  final combos = <_Combo>[];
  for (final p in PolicyKind.values) {
    for (final l in LearnerKind.values) {
      for (final t in TimingKind.values) {
        for (final m in MixKind.values) {
          combos.add(_simulate(p, l, t, m));
        }
      }
    }
  }
  return combos;
}

String _csvOf(List<_Combo> combos) {
  final b = StringBuffer();
  b.writeln('policy,learner,timing,mix,seq,stepIndex,kind,reviewTimeUtc,dayOffset,'
      'correct,rating,state,stability,difficulty,nextIntervalDays,totalReviews,'
      'correctReviews,isWeakReal,isWeakP3,mastered');
  for (final c in combos) {
    for (final s in c.steps) {
      b.writeln([
        c.policy.name,
        c.learner.name,
        c.timing.name,
        c.mix.name,
        s.seq,
        s.stepIndex,
        s.kind,
        s.timeUtc.toIso8601String(),
        s.dayOffset,
        s.correct ? 1 : 0,
        s.rating,
        s.state,
        s.stability.toStringAsFixed(6),
        s.difficulty.toStringAsFixed(6),
        s.nextIntervalDays,
        s.totalReviews,
        s.correctReviews,
        s.isWeakReal ? 1 : 0,
        s.isWeakP3 ? 1 : 0,
        s.mastered ? 1 : 0,
      ].join(','));
    }
  }
  return b.toString();
}

void _printAssumptions() {
  stdout.writeln('\nGIẢ ĐỊNH & GIỚI HẠN CỦA MÔ PHỎNG');
  stdout.writeln('  1. Mốc thời gian: lần học đầu = $_firstLearn (UTC). Cửa sổ 90 ngày = '
      '[lần học đầu, lần học đầu + 90 ngày].');
  stdout.writeln('  2. Mô phỏng KHÔNG mô hình hóa việc quên thật: đúng/sai là kịch bản cố định; '
      'kết quả chỉ cho thấy hệ quả của lịch và cờ isWeak, KHÔNG đo khả năng ghi nhớ.');
  stdout.writeln('  3. Lần học đầu của mỗi từ luôn = Good(3), qua WordProgressMapper.applyReview(existing=null).');
  stdout.writeln('  4. Chỉ mô phỏng các lần ÔN ĐÚNG HẠN: đúng hạn = ôn đúng nextReviewDate; '
      'trễ 1 ngày = nextReviewDate + 1 ngày.');
  stdout.writeln('  5. Tham số FSRS mặc định của app: desiredRetention 0.9, learningSteps/relearningSteps rỗng, '
      'enableFuzzing=false, maximumInterval 36500; thuật toán FSRS-6 (gói fsrs 2.0.1).');
  stdout.writeln('  6. Người học giả lập (i = số thứ tự lần ôn, tính từ 1): '
      '${_learnerLabel(LearnerKind.alwaysCorrect)}; ${_learnerLabel(LearnerKind.p80)}; '
      '${_learnerLabel(LearnerKind.p60)}.');
  stdout.writeln('  7. Kiểu trộn: (i) 100% MC; (ii) xen kẽ MC/Điền từ (lần lẻ MC, chẵn Điền); '
      '(iii) xen kẽ MC/Ôn tập (lần lẻ MC, chẵn Ôn tập — đúng→Good(3), sai→Again(1)).');
  stdout.writeln('  8. Dừng khi thời điểm ôn kế tiếp vượt ngày 90; trần an toàn 200 vòng. '
      'Số lần ôn trong bảng = số lần có thời điểm ≤ ngày 90.');
  stdout.writeln('  9. "Ngày" = số ngày lịch kể từ lần học đầu (DateTime.difference().inDays). '
      '"Trạng thái cuối" = trạng thái tại lần ôn cuối trong cửa sổ 90 ngày.');
  stdout.writeln('  10. mastered theo WordProgressClassifier của app (review + stability ≥ '
      '${LearningConstants.masteredStabilityDays} + totalReviews ≥ ${LearningConstants.masteredMinReviews}). '
      '% bước bị gắn isWeak tính trên các lần ôn (không tính lần học đầu).');
  stdout.writeln('  11. isWeak P3 là giả định chỉ tính trong script (KHÔNG sửa classifier thật): '
      'isWeak thật VÀ từng có ≥1 lần sai (rating = 1). Với P1/P2 cột P3 = không áp dụng (—).');
  stdout.writeln('  12. Chính sách so sánh: ${_policyLabel(PolicyKind.p1)}; ${_policyLabel(PolicyKind.p2)}; '
      '${_policyLabel(PolicyKind.p3)}.');
}

void _printSummary(List<_Combo> combos) {
  stdout.writeln('\n=== BẢNG TÓM TẮT 54 TỔ HỢP ===');
  stdout.writeln('  Quy ước: #Ôn = số lần ôn ≤ ngày 90; Mastered(lần/ngày) = lần ôn/ngày đạt '
      'Thuần thục lần đầu (không đạt nếu không đạt);');
  stdout.writeln('  Cuối:Md/Wt/W3 = trạng thái cuối (mastered / isWeak thật / isWeak P3); '
      'TừngW(thật/P3) = từng có isWeak ở bất kỳ lúc nào;');
  stdout.writeln('  Dcuối = difficulty cuối; %W(thật/P3) = phần trăm số bước bị gắn isWeak. '
      'Cột P3 = "—" với P1/P2.');
  final header = 'P | NL | TD | Trộn | #Ôn | Mastered(lần/ngày) | Cuối:Md/Wt/W3 | '
      'TừngW(thật/P3) | Dcuối | %W(thật/P3)';
  stdout.writeln(header);
  stdout.writeln('─' * header.length);
  for (final c in combos) {
    final md = c.firstMasteredIndex == null
        ? 'không đạt'
        : '${c.firstMasteredIndex}/${c.firstMasteredDay}';
    final endState = '${c.masteredAtEnd ? 1 : 0}/${c.last.isWeakReal ? 1 : 0}/'
        '${c.last.isWeakP3 ? 1 : 0}';
    final ever = c.policy == PolicyKind.p3
        ? '${c.weakRealEver ? 1 : 0}/${c.weakP3Ever ? 1 : 0}'
        : '${c.weakRealEver ? 1 : 0}/—';
    final pct = c.policy == PolicyKind.p3
        ? '${c.pctWeakReal.toStringAsFixed(1)}/${c.pctWeakP3.toStringAsFixed(1)}'
        : '${c.pctWeakReal.toStringAsFixed(1)}/—';
    stdout.writeln('${_policyName[c.policy]!} | ${_learnerName[c.learner]!} | '
        '${_timingName[c.timing]!} | ${_mixName[c.mix]!} | ${c.reviewCount} | '
        '$md | $endState | $ever | ${c.last.difficulty.toStringAsFixed(2)} | $pct');
  }
}

void _printCriteria(List<_Combo> combos) {
  final always = combos.where((c) => c.learner == LearnerKind.alwaysCorrect).toList();
  final p60 = combos.where((c) => c.learner == LearnerKind.p60).toList();
  stdout.writeln('\n=== ĐỐI CHIẾU TIÊU CHÍ (3 tiêu chí đã chốt trước) ===');

  final c1Fail = always.where((c) => c.weakRealEver).toList();
  stdout.writeln('(1) Người học LUÔN ĐÚNG không bao giờ bị isWeak (thật) — mọi tổ hợp.');
  stdout.writeln('    Kết quả: ${c1Fail.isEmpty ? 'ĐẠT' : 'KHÔNG ĐẠT'} — '
      '${c1Fail.length}/${always.length} tổ hợp từng bị isWeak thật.');
  for (final c in c1Fail) {
    stdout.writeln('      - ${c.shortLabel}: isWeak thật lần đầu ở lần ôn '
        '${c.firstWeakRealIndex}, difficulty cuối ${c.last.difficulty.toStringAsFixed(2)}.');
  }

  final c2Fail = p60.where((c) => !c.weakRealEver).toList();
  stdout.writeln('(2) Người học ~60% đúng bị isWeak ít nhất một lần.');
  stdout.writeln('    Kết quả: ${c2Fail.isEmpty ? 'ĐẠT' : 'KHÔNG ĐẠT'} — '
      '${p60.length - c2Fail.length}/${p60.length} tổ hợp từng bị isWeak thật.');
  for (final c in c2Fail) {
    stdout.writeln('      - ${c.shortLabel}: không bao giờ bị isWeak thật.');
  }

  final c3Fail = always.where((c) => c.firstMasteredIndex == null).toList();
  stdout.writeln('(3) Người học LUÔN ĐÚNG đạt mastered trong 90 ngày — mọi tổ hợp '
      '(số ngày/lần chỉ để so sánh).');
  stdout.writeln('    Kết quả: ${c3Fail.isEmpty ? 'ĐẠT' : 'KHÔNG ĐẠT'} — '
      '${always.length - c3Fail.length}/${always.length} tổ hợp đạt mastered.');
  for (final c in always) {
    final md = c.firstMasteredIndex == null
        ? 'không đạt'
        : 'lần ${c.firstMasteredIndex}, ngày ${c.firstMasteredDay} '
            '(Dcuối ${c.last.difficulty.toStringAsFixed(2)})';
    stdout.writeln('      - ${c.shortLabel}: $md');
  }
  stdout.writeln('\nGhi chú: chỉ báo cáo số liệu và đạt/không đạt; KHÔNG đề xuất đổi code app.');
}

void main(List<String> args) {
  final outPath =
      args.isNotEmpty ? args.first : 'build/fsrs_sim/fsrs_policies_sim.csv';

  stdout.writeln('=== P-SIM — Mô phỏng FSRS: chính sách rating (Hard vs Good) & quy tắc isWeak ===');
  stdout.writeln('Chạy: dart run --enable-asserts tool/simulate_fsrs_policies.dart');

  _printAssumptions();

  // Tính xác định: chạy toàn bộ mô phỏng 2 lần trong cùng tiến trình, so 2 chuỗi CSV.
  final combos1 = _runAll();
  final combos2 = _runAll();
  final csv1 = _csvOf(combos1);
  final csv2 = _csvOf(combos2);
  final sameInProcess = csv1 == csv2;

  stdout.writeln('\n=== KIỂM TRA TÍNH XÁC ĐỊNH ===');
  stdout.writeln('  Trong tiến trình: chạy toàn bộ mô phỏng 2 lần → 2 chuỗi CSV '
      '${sameInProcess ? 'BẰNG NHAU' : 'KHÁC NHAU'} (${csv1.length} ký tự).');
  if (!sameInProcess) {
    stdout.writeln('  LỖI: mô phỏng không xác định. Dừng.');
    exitCode = 1;
    return;
  }

  final outFile = File(outPath);
  outFile.parent.createSync(recursive: true);
  outFile.writeAsStringSync(csv1);
  final rows = csv1.trim().split('\n').length;
  stdout.writeln('  Đã ghi CSV: ${outFile.absolute.path} ($rows dòng kể cả tiêu đề).');
  stdout.writeln('  Kiểm tra ở mức shell: chạy script 2 lần ghi 2 file khác tên rồi `fc /b` '
      '(kết quả báo ở cuối task).');

  _printSummary(combos1);
  _printCriteria(combos1);
}




