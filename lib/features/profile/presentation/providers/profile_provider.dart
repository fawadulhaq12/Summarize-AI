import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../authentication/domain/entities/user_entity.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';

final selectedProfileTypeProvider = StateProvider<ProfileType?>((ref) {
  final user = ref.watch(authNotifierProvider).value;
  return user?.profileType ?? ProfileType.student;
});

final profileUpdateLoadingProvider = StateProvider<bool>((ref) => false);
