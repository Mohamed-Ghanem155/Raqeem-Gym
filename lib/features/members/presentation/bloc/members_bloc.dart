import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../../core/services/crm_service.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/member.dart';
import '../../domain/usecases/add_member.dart';
import '../../domain/usecases/get_members.dart';
import '../../domain/usecases/delete_member.dart';
import '../../domain/usecases/update_member.dart';
import '../../domain/usecases/search_members.dart';
import 'members_event.dart';
import 'members_state.dart';

class MembersBloc extends Bloc<MembersEvent, MembersState> {
  final GetMembers getMembers;
  final AddMember addMember;
  final DeleteMember deleteMember;
  final UpdateMember updateMember;
  final SearchMembers searchMembers;

  MembersBloc({
    required this.getMembers,
    required this.addMember,
    required this.deleteMember,
    required this.updateMember,
    required this.searchMembers,
  }) : super(MembersInitial()) {
    on<LoadMembersEvent>(_onLoadMembers);
    on<AddMemberEvent>(_onAddMember);
    on<DeleteMemberEvent>(_onDeleteMember);
    on<UpdateMemberEvent>(_onUpdateMember);
    on<SearchMembersEvent>(_onSearchMembers);
  }

  Future<void> _onLoadMembers(LoadMembersEvent event, Emitter<MembersState> emit) async {
    emit(MembersLoading(members: _currentMembers));
    final failureOrMembers = await getMembers(const NoParams());
    emit(failureOrMembers.fold(
      (failure) => MembersError(message: failure.message),
      (members) => MembersLoaded(members: members),
    ));
  }

  Future<void> _onAddMember(AddMemberEvent event, Emitter<MembersState> emit) async {
    final previousMembers = _currentMembers;
    final failureOrMember = await addMember(event.member);
    await failureOrMember.fold<Future<void>>(
      (failure) async =>
          emit(MembersActionError(message: failure.message, members: previousMembers)),
      (member) async {
        // رسالة الترحيب تُرسل بعد نجاح الحفظ فعلياً فقط
        try {
          await sl<CrmService>().triggerWelcome(member);
        } catch (e) {
          debugPrint('[MembersBloc] CRM welcome failed: $e');
        }
        emit(MembersActionSuccess(message: 'تمت إضافة العضو بنجاح', members: previousMembers));
        add(LoadMembersEvent()); // Reload list after adding
      },
    );
  }

  Future<void> _onDeleteMember(DeleteMemberEvent event, Emitter<MembersState> emit) async {
    final previousMembers = _currentMembers;
    final failureOrUnit = await deleteMember(event.id);
    failureOrUnit.fold(
      (failure) => emit(MembersActionError(message: failure.message, members: previousMembers)),
      (_) {
        emit(MembersActionSuccess(message: 'تم حذف العضو بنجاح', members: previousMembers));
        add(LoadMembersEvent()); // Reload list after deleting
      },
    );
  }

  Future<void> _onUpdateMember(UpdateMemberEvent event, Emitter<MembersState> emit) async {
    final previousMembers = _currentMembers;
    final failureOrUnit = await updateMember(event.member);
    failureOrUnit.fold(
      (failure) => emit(MembersActionError(message: failure.message, members: previousMembers)),
      (_) {
        emit(MembersActionSuccess(message: 'تم تحديث بيانات العضو بنجاح', members: previousMembers));
        add(LoadMembersEvent());
      },
    );
  }

  Future<void> _onSearchMembers(SearchMembersEvent event, Emitter<MembersState> emit) async {
    emit(MembersLoading(members: _currentMembers));
    final params = SearchMembersParams(query: event.query, filter: event.filter);
    final failureOrMembers = await searchMembers(params);
    emit(failureOrMembers.fold(
      (failure) => MembersError(message: failure.message),
      (members) => MembersLoaded(members: members),
    ));
  }

  /// آخر قائمة أعضاء محمّلة — تُستخدم لإبقاء الجدول ظاهراً أثناء تنفيذ عملية.
  List<Member> get _currentMembers {
    final current = state;
    if (current is MembersLoaded) return current.members;
    if (current is MembersLoading) return current.members;
    if (current is MembersActionSuccess) return current.members;
    if (current is MembersActionError) return current.members;
    return const [];
  }
}
