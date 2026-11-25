import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/auth_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/member.dart';
import '../bloc/members_bloc.dart';
import '../bloc/members_event.dart';
import '../bloc/members_state.dart';
import '../widgets/add_member_dialog.dart';
import '../widgets/edit_member_dialog.dart';
import '../widgets/member_profile_dialog.dart';
import '../widgets/mobile_member_card_widget.dart';

/// صفحة الأعضاء للموبايل فقط: Story avatars + بحث + Swipe actions + زر إضافة.
class MobileMembersPage extends StatefulWidget {
  const MobileMembersPage({super.key});

  @override
  State<MobileMembersPage> createState() => _MobileMembersPageState();
}

class _MobileMembersPageState extends State<MobileMembersPage> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    sl<MembersBloc>().add(LoadMembersEvent());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Member> _membersOf(MembersState state) {
    if (state is MembersLoaded) return state.members;
    if (state is MembersLoading) return state.members;
    if (state is MembersActionSuccess) return state.members;
    if (state is MembersActionError) return state.members;
    return const [];
  }

  void _onSearch(String value) {
    final query = value.trim();
    if (query.isEmpty) {
      sl<MembersBloc>().add(LoadMembersEvent());
    } else {
      sl<MembersBloc>().add(SearchMembersEvent(query: query, filter: 'الكل'));
    }
  }

  void _openAdd() {
    showDialog(
      context: context,
      builder: (_) => AddMemberDialog(
        onAdd: (member) => sl<MembersBloc>().add(AddMemberEvent(member: member)),
      ),
    );
  }

  void _openProfile(Member member) {
    showDialog(
      context: context,
      builder: (_) => MemberProfileDialog(
        member: member,
        onRenewed: () => sl<MembersBloc>().add(LoadMembersEvent()),
      ),
    );
  }

  void _openEdit(Member member) {
    showDialog(
      context: context,
      builder: (_) => EditMemberDialog(
        member: member,
        onEdit: (updated) =>
            sl<MembersBloc>().add(UpdateMemberEvent(member: updated)),
      ),
    );
  }

  void _confirmDelete(Member member) {
    if (!(sl<AuthService>().currentUser?.canDeleteMembers ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⛔ حذف الأعضاء متاح للمدير فقط'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: Text(
          'هل أنت متأكد من حذف العضو "${member.name}"؟\nسيتم حذف جميع بياناته بشكل نهائي.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              if (member.id != null) {
                sl<MembersBloc>().add(DeleteMemberEvent(id: member.id!));
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('حذف', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showQuickActions(Member member) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22.r)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.visibility_rounded),
              title: const Text('عرض الملف والتجديد'),
              onTap: () {
                Navigator.pop(context);
                _openProfile(member);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_rounded),
              title: const Text('تعديل البيانات'),
              onTap: () {
                Navigator.pop(context);
                _openEdit(member);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: Colors.red),
              title: const Text('حذف العضو', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                _confirmDelete(member);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<MembersBloc, MembersState>(
      listener: (context, state) {
        if (state is MembersActionSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message), backgroundColor: Colors.green.shade700),
          );
        } else if (state is MembersActionError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message), backgroundColor: Colors.red.shade700),
          );
        }
      },
      child: BlocBuilder<MembersBloc, MembersState>(
        builder: (context, state) {
          final members = _membersOf(state);

          return Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 8.h),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _search,
                        onChanged: _onSearch,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'ابحث بالاسم أو الكود أو الهاتف...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: EdgeInsets.symmetric(vertical: 12.h),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14.r),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Container(
                      decoration: BoxDecoration(
                        gradient: AppTheme.accentGradient,
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                      child: IconButton(
                        tooltip: 'إضافة عضو',
                        icon: const Icon(Icons.add_rounded, color: Colors.white),
                        onPressed: _openAdd,
                      ),
                    ),
                  ],
                ),
              ),
              if (members.isNotEmpty) _buildStories(members),
              Expanded(
                child: state is MembersLoading && members.isEmpty
                    ? Center(
                        child: CircularProgressIndicator(color: AppTheme.accentColor),
                      )
                    : state is MembersError
                        ? Center(child: Text(state.message))
                        : members.isEmpty
                            ? const Center(child: Text('لا يوجد أعضاء مطابقون'))
                            : ListView.separated(
                                padding: EdgeInsets.fromLTRB(12.w, 6.h, 12.w, 20.h),
                                itemCount: members.length,
                                separatorBuilder: (_, __) => SizedBox(height: 10.h),
                                itemBuilder: (context, i) {
                                  final member = members[i];
                                  return Dismissible(
                                    key: ValueKey(
                                      'member_${member.id ?? member.code ?? member.name}_$i',
                                    ),
                                    direction: DismissDirection.horizontal,
                                    background: _swipeBackground(
                                      Colors.green.shade700,
                                      Icons.edit_rounded,
                                      'تعديل',
                                      Alignment.centerLeft,
                                    ),
                                    secondaryBackground: _swipeBackground(
                                      Colors.red.shade700,
                                      Icons.delete_rounded,
                                      'حذف',
                                      Alignment.centerRight,
                                    ),
                                    confirmDismiss: (direction) async {
                                      if (direction == DismissDirection.startToEnd) {
                                        _openEdit(member);
                                      } else {
                                        _confirmDelete(member);
                                      }
                                      return false; // الإجراء يتم عبر النافذة
                                    },
                                    child: GestureDetector(
                                      onLongPress: () => _showQuickActions(member),
                                      child: MobileMemberCardWidget(
                                        member: member,
                                        onViewProfile: () => _openProfile(member),
                                        onEdit: () => _openEdit(member),
                                        onDelete: () => _confirmDelete(member),
                                      ),
                                    ),
                                  );
                                },
                              ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStories(List<Member> members) {
    final active = members.where((m) => m.status.trim() == 'نشط').take(20).toList();
    if (active.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 88.h,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        itemCount: active.length,
        separatorBuilder: (_, __) => SizedBox(width: 10.w),
        itemBuilder: (context, i) {
          final member = active[i];
          return SizedBox(
            width: 58.w,
            child: InkWell(
              onTap: () => _openProfile(member),
              child: Column(
                children: [
                  Container(
                    padding: EdgeInsets.all(2.r),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppTheme.accentGradient,
                    ),
                    child: CircleAvatar(
                      radius: 25.r,
                      backgroundColor: Colors.white,
                      child: Text(
                        member.name.isNotEmpty ? member.name[0] : 'U',
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.accentColor,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 5.h),
                  Text(
                    member.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10.sp, color: AppTheme.textColor),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _swipeBackground(
    Color color,
    IconData icon,
    String label,
    Alignment alignment,
  ) {
    return Container(
      alignment: alignment,
      padding: EdgeInsets.symmetric(horizontal: 18.w),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 20.r),
          SizedBox(width: 6.w),
          Text(label, style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
