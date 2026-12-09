/// Web build: desktop Google sign-in is not used.
class DesktopGoogle {
  static Future<Map<String, String>> signIn() async => throw UnsupportedError('desktop only');
}
