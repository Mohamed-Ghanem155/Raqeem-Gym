import 'package:equatable/equatable.dart';
import '../../domain/entities/payment.dart';

abstract class PaymentsEvent extends Equatable {
  const PaymentsEvent();

  @override
  List<Object> get props => [];
}

class LoadPaymentsEvent extends PaymentsEvent {}

class AddPaymentEvent extends PaymentsEvent {
  final Payment payment;

  const AddPaymentEvent({required this.payment});

  @override
  List<Object> get props => [payment];
}

class DeletePaymentEvent extends PaymentsEvent {
  final int id;
  const DeletePaymentEvent({required this.id});
  @override
  List<Object> get props => [id];
}
