class DatabaseException implements Exception {
  final String message;
  DatabaseException([this.message = 'حدث خطأ في قاعدة البيانات المحلية']);
}

class ServerException implements Exception {
  final String message;
  ServerException([this.message = 'حدث خطأ في السيرفر']);
}
