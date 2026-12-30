import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/usecases/usecase.dart';
import '../../domain/usecases/get_subscriptions.dart';
import '../../domain/usecases/renew_subscription.dart';
import '../../domain/usecases/freeze_subscription.dart';
import '../../domain/usecases/unfreeze_subscription.dart';
import 'subscriptions_event.dart';
import 'subscriptions_state.dart';

class SubscriptionsBloc extends Bloc<SubscriptionsEvent, SubscriptionsState> {
  final GetSubscriptions getSubscriptions;
  final RenewSubscription renewSubscription;
  final FreezeSubscription freezeSubscription;
  final UnfreezeSubscription unfreezeSubscription;

  SubscriptionsBloc({
    required this.getSubscriptions,
    required this.renewSubscription,
    required this.freezeSubscription,
    required this.unfreezeSubscription,
  }) : super(SubscriptionsInitial()) {
    on<LoadSubscriptionsEvent>(_onLoadSubscriptions);
    on<RenewSubscriptionEvent>(_onRenewSubscription);
    on<FreezeSubscriptionEvent>(_onFreezeSubscription);
    on<UnfreezeSubscriptionEvent>(_onUnfreezeSubscription);
  }

  Future<void> _onLoadSubscriptions(LoadSubscriptionsEvent event, Emitter<SubscriptionsState> emit) async {
    emit(SubscriptionsLoading());
    final failureOrSubscriptions = await getSubscriptions(const NoParams());
    emit(failureOrSubscriptions.fold(
      (failure) => SubscriptionsError(message: failure.message),
      (subscriptions) => SubscriptionsLoaded(subscriptions: subscriptions),
    ));
  }

  Future<void> _onRenewSubscription(RenewSubscriptionEvent event, Emitter<SubscriptionsState> emit) async {
    final currentState = state;
    emit(SubscriptionsLoading());
    
    final params = RenewSubscriptionParams(
      memberId: event.memberId,
      newType: event.newType,
      price: event.price,
      newEndDate: event.newEndDate,
      paymentMethod: event.paymentMethod,
    );

    final failureOrUnit = await renewSubscription(params);
    
    failureOrUnit.fold(
      (failure) {
        emit(SubscriptionsError(message: failure.message));
        if (currentState is SubscriptionsLoaded) {
          emit(currentState);
        }
      },
      (_) {
        emit(SubscriptionRenewedSuccess());
        add(LoadSubscriptionsEvent());
      },
    );
  }

  Future<void> _onFreezeSubscription(FreezeSubscriptionEvent event, Emitter<SubscriptionsState> emit) async {
    final currentState = state;
    emit(SubscriptionsLoading());

    final params = FreezeSubscriptionParams(
      memberId: event.memberId,
      freezeDays: event.freezeDays,
      reason: event.reason,
    );

    final failureOrUnit = await freezeSubscription(params);

    failureOrUnit.fold(
      (failure) {
        emit(SubscriptionsError(message: failure.message));
        if (currentState is SubscriptionsLoaded) {
          emit(currentState);
        }
      },
      (_) {
        emit(const SubscriptionFrozenSuccess());
        add(LoadSubscriptionsEvent());
      },
    );
  }

  Future<void> _onUnfreezeSubscription(UnfreezeSubscriptionEvent event, Emitter<SubscriptionsState> emit) async {
    final currentState = state;
    emit(SubscriptionsLoading());

    final params = UnfreezeSubscriptionParams(memberId: event.memberId);
    final failureOrUnit = await unfreezeSubscription(params);

    failureOrUnit.fold(
      (failure) {
        emit(SubscriptionsError(message: failure.message));
        if (currentState is SubscriptionsLoaded) {
          emit(currentState);
        }
      },
      (_) {
        emit(const SubscriptionUnfrozenSuccess());
        add(LoadSubscriptionsEvent());
      },
    );
  }
}
