import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vocaboost_app/features/learning/domain/study_session_sink.dart';
import 'package:vocaboost_app/features/learning/presentation/providers/learning_providers.dart';

void main() {
  test('studySessionSinkProvider mặc định vẫn là NoopStudySessionSink', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(
      container.read(studySessionSinkProvider),
      isA<NoopStudySessionSink>(),
    );
  });
}
