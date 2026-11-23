import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/usecases/usecase.dart';
import '../../domain/usecases/get_trainers.dart';
import '../../domain/usecases/add_trainer.dart';
import '../../domain/usecases/delete_trainer.dart';
import '../../domain/usecases/get_pt_subscriptions.dart';
import '../../domain/usecases/add_pt_subscription.dart';
import '../../domain/usecases/deduct_pt_session.dart';
import 'pt_event.dart';
import 'pt_state.dart';
import '../../data/datasources/pt_local_data_source.dart';
import '../../data/models/trainer_model.dart';
import '../../../../injection_container.dart';

class PtBloc extends Bloc<PtEvent, PtState> {
  final GetTrainers getTrainers;
  final AddTrainer addTrainer;
  final DeleteTrainer deleteTrainer;
  final GetPtSubscriptions getPtSubscriptions;
  final AddPtSubscription addPtSubscription;
  final DeductPtSession deductPtSession;

  PtBloc({
    required this.getTrainers,
    required this.addTrainer,
    required this.deleteTrainer,
    required this.getPtSubscriptions,
    required this.addPtSubscription,
    required this.deductPtSession,
  }) : super(PtInitial()) {
    on<LoadPtDataEvent>(_onLoadPtData);
    on<AddTrainerEvent>(_onAddTrainer);
    on<UpdateTrainerEvent>(_onUpdateTrainer);
    on<DeleteTrainerEvent>(_onDeleteTrainer);
    on<AddPtSubscriptionEvent>(_onAddPtSubscription);
    on<DeductPtSessionEvent>(_onDeductPtSession);
  }

  Future<void> _onUpdateTrainer(UpdateTrainerEvent event, Emitter<PtState> emit) async {
    try {
      final ds = sl<PtLocalDataSource>();
      await ds.updateTrainer(TrainerModel.fromEntity(event.trainer));
      emit(const PtActionSuccess('تم تحديث بيانات وجدولة المدرب بنجاح'));
      add(LoadPtDataEvent());
    } catch (e) {
      emit(const PtError('تعذر تحديث بيانات المدرب'));
    }
  }

  Future<void> _onLoadPtData(LoadPtDataEvent event, Emitter<PtState> emit) async {
    emit(PtLoading());

    final trainersResult = await getTrainers(const NoParams());
    final subsResult = await getPtSubscriptions(const NoParams());

    trainersResult.fold(
      (failure) => emit(PtError(failure.message)),
      (trainers) {
        subsResult.fold(
          (failure) => emit(PtError(failure.message)),
          (subscriptions) => emit(PtLoaded(trainers: trainers, subscriptions: subscriptions)),
        );
      },
    );
  }

  Future<void> _onAddTrainer(AddTrainerEvent event, Emitter<PtState> emit) async {
    final result = await addTrainer(event.trainer);
    result.fold(
      (failure) => emit(PtError(failure.message)),
      (_) {
        emit(const PtActionSuccess('تمت إضافة المدرب بنجاح'));
        add(LoadPtDataEvent());
      },
    );
  }

  Future<void> _onDeleteTrainer(DeleteTrainerEvent event, Emitter<PtState> emit) async {
    final result = await deleteTrainer(event.trainerId);
    result.fold(
      (failure) => emit(PtError(failure.message)),
      (_) {
        emit(const PtActionSuccess('تم حذف المدرب بنجاح'));
        add(LoadPtDataEvent());
      },
    );
  }

  Future<void> _onAddPtSubscription(AddPtSubscriptionEvent event, Emitter<PtState> emit) async {
    final result = await addPtSubscription(event.subscription);
    result.fold(
      (failure) => emit(PtError(failure.message)),
      (_) {
        emit(const PtActionSuccess('تم تسجيل اشتراك التدريب الخاص بنجاح وإثبات الإيراد بالخزينة'));
        add(LoadPtDataEvent());
      },
    );
  }

  Future<void> _onDeductPtSession(DeductPtSessionEvent event, Emitter<PtState> emit) async {
    final result = await deductPtSession(
      DeductPtSessionParams(
        ptSubscriptionId: event.ptSubscriptionId,
        notes: event.notes,
      ),
    );

    result.fold(
      (failure) => emit(PtError(failure.message)),
      (_) {
        emit(const PtActionSuccess('تم تسجيل الحصة وخصمها من الرصيد بنجاح! 💪'));
        add(LoadPtDataEvent());
      },
    );
  }
}
