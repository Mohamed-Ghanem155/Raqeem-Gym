import 'package:equatable/equatable.dart';
import '../../domain/entities/payment.dart';

abstract class PaymentsState extends Equatable {
  const PaymentsState();

  @override
  List<Object> get props => [];
}

class PaymentsInitial extends PaymentsState {}

class PaymentsLoading extends PaymentsState {}

class PaymentsLoaded extends PaymentsState {
  final List<Payment> payments;

  const PaymentsLoaded({required this.payments});

  @override
  List<Object> get props => [payments];
}

class PaymentsError extends PaymentsState {
  final String message;

  const PaymentsError({required this.message});

  @override
  List<Object> get props => [message];
}

/// فشل عملية إضافة/حذف (لا يُخفي الجدول، يُعرض كإشعار فقط).
class PaymentsActionError extends PaymentsState {
  final String message;

  const PaymentsActionError({required this.message});

  @override
  List<Object> get props => [message];
}

class PaymentAddedSuccess extends PaymentsState {}

class PaymentDeletedSuccess extends PaymentsState {}
