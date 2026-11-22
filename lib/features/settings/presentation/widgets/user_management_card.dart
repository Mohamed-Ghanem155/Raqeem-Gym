import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/models/app_user.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../injection_container.dart';
import 'package:gym/core/utils/platform_utils.dart';

class UserManagementCard extends StatefulWidget {
  const UserManagementCard({super.key});

  @override
  State<UserManagementCard> createState() => _UserManagementCardState();
}

class _UserManagementCardState extends State<UserManagementCard> {
  final _authService = sl<AuthService>();
  List<AppUser> _users = [];
  bool _isLoading = true;
  final Set<int> _revealedPins = <int>{};

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    final list = await _authService.getAllUsers();
    if (mounted) {
      setState(() {
        _users = list;
        _isLoading = false;
      });
    }
  }

  void _showAddEditUserDialog({AppUser? userToEdit}) {
    final isEditing = userToEdit != null;
    final nameController = TextEditingController(text: userToEdit?.displayName ?? '');
    final usernameController = TextEditingController(text: userToEdit?.username ?? '');
    final pinController = TextEditingController(text: userToEdit?.pin ?? '');
    final passwordController = TextEditingController();
    final phoneController = TextEditingController(text: userToEdit?.phone ?? '');
    UserRole selectedRole = userToEdit?.role ?? UserRole.receptionist;
    bool isActive = userToEdit?.isActive ?? true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Icon(
                  isEditing ? Icons.edit_note_rounded : Icons.person_add_alt_1_rounded,
                  color: AppTheme.primaryColor,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Text(
                  isEditing ? 'تعديل بيانات الموظف' : 'إضافة موظف جديد للنظام',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
            content: SizedBox(
              width: PlatformUtils.dialogWidth(context, 440),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'اسم الموظف الثلاثي *',
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: usernameController,
                      enabled: !isEditing, // Username immutable after creation
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'اسم المستخدم للدخول (Username) *',
                        prefixIcon: Icon(Icons.account_circle_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<UserRole>(
                      initialValue: selectedRole,
                      decoration: const InputDecoration(
                        labelText: 'الدور والصلاحية *',
                        prefixIcon: Icon(Icons.shield_outlined),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: UserRole.admin,
                          child: Text('مدير النظام (صلاحية كاملة للمالك 👑)'),
                        ),
                        DropdownMenuItem(
                          value: UserRole.receptionist,
                          child: Text('موظف استقبال (كاشير - بدون أرباح أو حذف 🎧)'),
                        ),
                        DropdownMenuItem(
                          value: UserRole.trainer,
                          child: Text('كابتن / مدرب صالة (جلسات PT فقط 🏋️)'),
                        ),
                      ],
                      onChanged: (role) {
                        if (role != null) setDialogState(() => selectedRole = role);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: pinController,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      decoration: const InputDecoration(
                        labelText: 'رمز PIN السريع (4 أرقام) *',
                        hintText: 'مثال: 1234',
                        prefixIcon: Icon(Icons.dialpad_rounded),
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: passwordController,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: isEditing ? 'كلمة المرور الجديدة (اختياري)' : 'كلمة المرور *',
                        hintText: isEditing ? 'اتركه فارغاً للإبقاء على الحالية' : 'كلمة مرور الدخول',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: phoneController,
                      decoration: const InputDecoration(
                        labelText: 'رقم هاتف الموظف (اختياري)',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    if (isEditing) ...[
                      const SizedBox(height: 8),
                      SwitchListTile(
                        title: const Text('حساب نشط ومفعل', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                        value: isActive,
                        activeThumbColor: Colors.green,
                        onChanged: (val) => setDialogState(() => isActive = val),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final nav = Navigator.of(ctx);

                  final name = nameController.text.trim();
                  final username = usernameController.text.trim().toLowerCase();
                  final pin = pinController.text.trim();
                  final pass = passwordController.text.trim();

                  if (name.isEmpty || username.isEmpty || pin.isEmpty) {
                    messenger.showSnackBar(
                      const SnackBar(content: Text('يرجى ملء جميع الحقول المطلوبة')),
                    );
                    return;
                  }

                  if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
                    messenger.showSnackBar(
                      const SnackBar(content: Text('رمز PIN يجب أن يكون 4 أرقام')),
                    );
                    return;
                  }

                  // تفرّد PIN بين الحسابات (يمنع الدخول بالخطأ إلى حساب آخر)
                  final pinAvailable = await _authService.isPinAvailable(
                    pin,
                    excludeUserId: userToEdit?.id,
                  );
                  if (!pinAvailable) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('❌ رمز PIN مستخدم بالفعل في حساب آخر، اختر رمزاً مختلفاً'),
                        backgroundColor: Colors.red,
                      ),
                    );
                    return;
                  }

                  if (!isEditing && pass.isEmpty) {
                    messenger.showSnackBar(
                      const SnackBar(content: Text('يرجى إدخال كلمة مرور للمستخدم الجديد')),
                    );
                    return;
                  }

                  if (isEditing && pass.isNotEmpty && pass.trim().length < 6) {
                    messenger.showSnackBar(
                      const SnackBar(content: Text('كلمة المرور يجب أن تكون 6 أحرف على الأقل')),
                    );
                    return;
                  }

                  try {
                    if (isEditing) {
                      final updated = userToEdit.copyWith(
                        displayName: name,
                        role: selectedRole,
                        pin: pin,
                        phone: phoneController.text.trim(),
                        isActive: isActive,
                      );
                      await _authService.updateUser(updated, newPassword: pass.isNotEmpty ? pass : null);
                    } else {
                      final newUser = AppUser(
                        username: username,
                        displayName: name,
                        role: selectedRole,
                        pin: pin,
                        phone: phoneController.text.trim(),
                        isActive: true,
                        createdAt: DateTime.now().toIso8601String(),
                      );
                      await _authService.createUser(newUser, pass);
                    }

                    nav.pop();
                    _loadUsers();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(isEditing ? 'تم تعديل بيانات الموظف بنجاح' : 'تم إضافة الموظف بنجاح ✅'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  } catch (e) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('خطأ: ${e.toString()}'), backgroundColor: Colors.red),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                ),
                child: Text(isEditing ? 'حفظ التعديلات' : 'إضافة الموظف'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmDeleteUser(AppUser user) {
    if (user.username == 'admin') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا يمكن حذف حساب مدير النظام الرئيسي! ⚠️'), backgroundColor: Colors.orange),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد حذف الحساب'),
        content: Text('هل أنت متأكد من حذف حساب الموظف "${user.displayName}"؟ لن يتمكن من تسجيل الدخول بعد الآن.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await _authService.deleteUser(user.id!);
                _loadUsers();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم حذف حساب الموظف بنجاح'), backgroundColor: Colors.green),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
                  );
                }
              }
            },
            child: const Text('تأكيد الحذف'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.manage_accounts_rounded, color: AppTheme.primaryColor, size: 24),
                  ),
                  const SizedBox(width: 14),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'إدارة الموظفين وصلاحيات الوصول 👥',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'تحديد صلاحيات الكاشير والمدربين، حجب الأرباح عن الموظفين، ومنع التلاعب المالي',
                        style: TextStyle(fontSize: 12, color: AppTheme.textLightColor),
                      ),
                    ],
                  ),
                ],
              ),
              ElevatedButton.icon(
                icon: const Icon(Icons.person_add_rounded, size: 16),
                label: const Text('+ إضافة موظف جديد'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => _showAddEditUserDialog(),
              ),
            ],
          ),

          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 12),

          // Users List
          if (_isLoading)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else if (_users.isEmpty)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('لا يوجد موظفون مسجلون')))
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _users.length,
              separatorBuilder: (_, __) => Divider(color: Colors.grey.shade100, height: 16),
              itemBuilder: (context, index) {
                final user = _users[index];
                IconData roleIcon;
                Color roleColor;

                switch (user.role) {
                  case UserRole.admin:
                    roleIcon = Icons.admin_panel_settings_rounded;
                    roleColor = Colors.orange.shade900;
                    break;
                  case UserRole.receptionist:
                    roleIcon = Icons.headset_mic_rounded;
                    roleColor = Colors.blue.shade800;
                    break;
                  case UserRole.trainer:
                    roleIcon = Icons.fitness_center_rounded;
                    roleColor = Colors.purple.shade700;
                    break;
                }

                return Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: roleColor.withValues(alpha: 0.1),
                      child: Icon(roleIcon, color: roleColor, size: 20),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.displayName,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          Text(
                            '@${user.username} ${user.phone != null ? '• ${user.phone}' : ''}',
                            style: const TextStyle(color: AppTheme.textLightColor, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: roleColor.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: roleColor.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          user.roleText,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: roleColor),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Row(
                        children: [
                          const Icon(Icons.dialpad_rounded, size: 18, color: AppTheme.textLightColor),
                          const SizedBox(width: 4),
                          Text(
                            user.pin != null
                                ? (_revealedPins.contains(user.id) ? 'PIN: ${user.pin}' : 'PIN: ••••')
                                : 'بدون PIN',
                            style: const TextStyle(fontSize: 12, fontFamily: 'monospace', fontWeight: FontWeight.bold),
                          ),
                          if (user.pin != null)
                            Semantics(
                              label: _revealedPins.contains(user.id) ? 'إخفاء رمز PIN' : 'إظهار رمز PIN',
                              button: true,
                              child: IconButton(
                                padding: const EdgeInsets.all(8),
                                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                                iconSize: 18,
                                tooltip: 'إظهار/إخفاء رمز PIN',
                                icon: Icon(
                                  _revealedPins.contains(user.id)
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded,
                                  color: AppTheme.textLightColor,
                                ),
                                onPressed: () {
                                  final uid = user.id;
                                  if (uid == null) return;
                                  setState(() {
                                    if (_revealedPins.contains(uid)) {
                                      _revealedPins.remove(uid);
                                    } else {
                                      _revealedPins.add(uid);
                                    }
                                  });
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: user.isActive ? Colors.green.shade50 : Colors.red.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        user.isActive ? 'مفعل 🟢' : 'معطل 🔴',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: user.isActive ? Colors.green.shade800 : Colors.red.shade700),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Semantics(
                      label: 'تعديل بيانات الموظف',
                      button: true,
                      child: IconButton(
                        icon: Icon(Icons.edit_outlined, size: 20, color: Colors.blue.shade700),
                        tooltip: 'تعديل',
                        onPressed: () => _showAddEditUserDialog(userToEdit: user),
                      ),
                    ),
                    if (user.username != 'admin')
                      Semantics(
                        label: 'حذف حساب الموظف',
                        button: true,
                        child: IconButton(
                          icon: Icon(Icons.delete_outline_rounded, size: 20, color: Colors.red.shade700),
                          tooltip: 'حذف',
                          onPressed: () => _confirmDeleteUser(user),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}
