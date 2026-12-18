final class AuthFormValidators {
  static final _email = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );
  static final _name = RegExp(r"^[a-zA-Z\s'-]{2,50}$");
  static final _letter = RegExp(r'[A-Za-z]');
  static final _number = RegExp(r'[0-9]');

  static String? email(String? value) => _email.hasMatch(value?.trim() ?? '')
      ? null
      : 'Enter a valid email address.';

  static String? name(String? value) =>
      _name.hasMatch(value?.trim() ?? '') ? null : 'Enter a valid full name.';

  static String? signInPassword(String? value) {
    if (value == null || value.isEmpty) return 'Password is required.';
    return value.length >= 6 ? null : 'Use at least 6 characters.';
  }

  static String? newPassword(String? value) {
    if (value == null || value.isEmpty) return 'Password is required.';
    if (value != value.trim()) return 'Remove spaces at the start or end.';
    if (value.length < 8 ||
        !_letter.hasMatch(value) ||
        !_number.hasMatch(value)) {
      return 'Use at least 8 characters with letters and numbers.';
    }
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Confirm your password.';
    return value == password ? null : 'Passwords do not match.';
  }
}
