import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'platform_utils.dart';

/// مجلد التصدير البديل داخل مستندات التطبيق — يُستخدم عندما تمنع
/// بيئة النظام نافذة اختيار المجلد (مثل DBus portal على بعض لينكس)،
/// حتى يظل التصدير ممكنًا من داخل التطبيق ويظهر المسار للمشغّل.
Future<String> fallbackExportDirectory() async {
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory(p.join(docs.path, 'RaqeemGymExports'));
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  return dir.path;
}

/// يرجع المجلد الذي يُحفظ فيه أي ملف مصدّر (تقارير / نسخ احتياطية / بطاقات).
///
/// - على Windows/Linux/macOS/Android: يفتح مربع اختيار مجلد كما كان الحال
///   دائماً (سلوك الديسكتوب لم يتغير).
/// - على iOS (iPad/iPhone): نظام iOS لا يوفّر مربع «اختيار مجلد حفظ»،
///   لذلك نستخدم مجلد المستندات الخاص بالتطبيق، وهو ظاهر للمستخدم داخل تطبيق
///   Files بفضل `UIFileSharingEnabled` في Info.plist.
/// - لو فشلت نافذة الاختيار نفسها (DBus portal مثلًا) لا يفشل التصدير:
///   نرجع لمجلد التصدير البديل داخل المستندات، والمسار يظهر في رسالة النجاح.
///   إلغاء المشغّل للنافذة يرجع `null` كما هو ولا يصدّر شيئًا.
Future<String?> pickExportDirectory({required String dialogTitle}) async {
  if (PlatformUtils.isIOS) {
    final dir = await getApplicationDocumentsDirectory();
    return dir.path;
  }
  try {
    // ignore: deprecated_member_use
    return await FilePicker.getDirectoryPath(dialogTitle: dialogTitle);
  } catch (_) {
    return fallbackExportDirectory();
  }
}

/// مسار ملف داخل مجلد التصدير بفاصل المنصة الصحيح — لا يُبنى يدويًا
/// بـ `\\` (ويندوز) فيطلع على لينكس/ماك ملفًا في HOME باسمه باك سلاش.
String exportFilePath(String directory, String fileName) =>
    p.join(directory, fileName);
