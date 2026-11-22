import 'package:flutter/foundation.dart';

/// ناقل أحداث خفيف بين شاشة الهيكل (F-keys) وصفحات التطبيق.
///
/// يحل مشكلة ترتيبين محتملين لضغط F2:
///   1) الضغط من تبويب آخر → الصفحة تُبنى بعد setState، فيفوتها حدث النقر.
///      الحل: علم "طلب معلّق" يُستهلَك (يفتح مرة واحدة بالضبط).
///   2) الضغط والتبويبات موجود مسبقاً → إشعار ValueNotifier.
class DialogBus {
  DialogBus._();

  static final DialogBus _instance = DialogBus._();
  factory DialogBus() => _instance;

  /// إشعار حي (كما هو مفيد لصفحات موجودة مسبقاً)
  final ValueNotifier<int> addMemberRequest = ValueNotifier<int>(0);

  bool _pendingAddMember = false;

  /// يُستدعى من الهيكل عند F2
  void requestAddMember() {
    _pendingAddMember = true;
    addMemberRequest.value++;
  }

  /// هل يوجد طلب إضافة معلّق لم يُعالَج بعد؟ (يُستهلك عند الاستدعاء — يفتح مرة واحدة)
  bool consumeAddMemberRequest() {
    if (_pendingAddMember) {
      _pendingAddMember = false;
      return true;
    }
    return false;
  }
}
