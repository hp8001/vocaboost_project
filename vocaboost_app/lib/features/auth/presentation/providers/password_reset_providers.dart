import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/password_reset_service.dart';
import 'auth_providers.dart';

final passwordResetServiceProvider = Provider<PasswordResetService>(
  (ref) => FirebasePasswordResetService(ref.watch(firebaseAuthProvider)),
);
