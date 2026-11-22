import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'platform_utils.dart';

/// يرجع المجلد الذي يُحفظ فيه أي ملف مصدّر (تقارير / نسخ احتياطية / بطاقات).
///
/// - على Windows/Linux/macOS/Android: يفتح مربع اختيار مجلد كما كان الحال
///   دائماً (سلوك الديسكتوب لم يتغير).
/// - على iOS (iPad/iPhone): نظام iOS لا يوفّر مربع «اختيار مجلد حفظ»،
///   لذلك نستخدم مجلد المستندات الخاص بالتطبيق، وهو ظاهر للمستخدم داخل تطبيق
///   Files بفضل `UIFileSharingEnabled` في Info.plist.
Future<String?> pickExportDirectory({required String dialogTitle}) async {
  if (PlatformUtils.isIOS) {
    final dir = await getApplicationDocumentsDirectory();
    return dir.path;
  }
  // ignore: deprecated_member_use
  return FilePicker.getDirectoryPath(dialogTitle: dialogTitle);
}
