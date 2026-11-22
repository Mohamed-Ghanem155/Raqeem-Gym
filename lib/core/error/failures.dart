abstract class Failure {
  final String message;
  Failure(this.message);
}

class DatabaseFailure extends Failure {
  DatabaseFailure([super.message = 'حدث خطأ في قاعدة البيانات المحلية']);
}

class ServerFailure extends Failure {
  ServerFailure([super.message = 'حدث خطأ في السيرفر']);
}

class CacheFailure extends Failure {
  CacheFailure([super.message = 'حدث خطأ في التخزين المؤقت']);
}
