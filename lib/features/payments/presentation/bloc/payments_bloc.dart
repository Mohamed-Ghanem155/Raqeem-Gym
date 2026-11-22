import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/usecases/usecase.dart';
import '../../domain/usecases/get_payments.dart';
import '../../domain/usecases/add_payment.dart';
import '../../domain/usecases/delete_payment.dart';
import 'payments_event.dart';
import 'payments_state.dart';

class PaymentsBloc extends Bloc<PaymentsEvent, PaymentsState> {
  final GetPayments getPayments;
  final AddPayment addPayment;
  final DeletePayment deletePayment;

  PaymentsBloc({
    required this.getPayments,
    required this.addPayment,
    required this.deletePayment,
  }) : super(PaymentsInitial()) {
    on<LoadPaymentsEvent>(_onLoadPayments);
    on<AddPaymentEvent>(_onAddPayment);
    on<DeletePaymentEvent>(_onDeletePayment);
  }

  Future<void> _onLoadPayments(LoadPaymentsEvent event, Emitter<PaymentsState> emit) async {
    emit(PaymentsLoading());
    final failureOrPayments = await getPayments(const NoParams());
    emit(failureOrPayments.fold(
      (failure) => PaymentsError(message: failure.message),
      (payments) => PaymentsLoaded(payments: payments),
    ));
  }

  Future<void> _onAddPayment(AddPaymentEvent event, Emitter<PaymentsState> emit) async {
    final failureOrUnit = await addPayment(event.payment);

    failureOrUnit.fold(
      (failure) => emit(PaymentsActionError(message: failure.message)),
      (_) {
        emit(PaymentAddedSuccess());
        add(LoadPaymentsEvent());
      },
    );
  }

  Future<void> _onDeletePayment(DeletePaymentEvent event, Emitter<PaymentsState> emit) async {
    final failureOrUnit = await deletePayment(event.id);
    failureOrUnit.fold(
      (failure) => emit(PaymentsActionError(message: failure.message)),
      (_) {
        emit(PaymentDeletedSuccess());
        add(LoadPaymentsEvent());
      },
    );
  }
}
