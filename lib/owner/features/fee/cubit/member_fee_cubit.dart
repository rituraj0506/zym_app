import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zymmanagement/network/app_error.dart';
import '../../../../api_serves/fee_details_api_service.dart';
import 'member_fee_state.dart';


class MemberFeeCubit extends Cubit<MemberFeeState> {

  MemberFeeCubit()
      : super(MemberFeeInitial());

  Future<void> getPaymentHistory(
      String memberId) async {

    try {

      emit(MemberFeeLoading());

      final response =
      await FeeDetailsApiService
          .memberPaymentHistory(memberId);

      emit(
        MemberPaymentHistoryLoaded(
          response,
        ),
      );

    } catch (e) {

      emit(
        MemberFeeError(
          errorText(e),
        ),
      );
    }
  }

  Future<void> getPaymentReceipt(
      String paymentId) async {

    try {

      emit(MemberFeeLoading());

      final response =
      await FeeDetailsApiService
          .memberPaymentReceipt(paymentId);

      emit(
        MemberPaymentReceiptLoaded(
          response,
        ),
      );

    } catch (e) {

      emit(
        MemberFeeError(
          errorText(e),
        ),
      );
    }
  }


  Future<void> downloadLatestReceiptPdf(
      String memberId) async {

    try {

      emit(MemberFeeLoading());

      final history =
      await FeeDetailsApiService
          .memberPaymentHistory(memberId);

      if (history.data == null ||
          history.data!.isEmpty) {

        emit(
          MemberFeeError(
            "No payment history found",
          ),
        );

        return;
      }

      final latestPayment = history.data!.first;

      if ((latestPayment.amount ?? 0) <= 0) {
        emit(
          MemberFeeError(
            "No receipt available for pre-existing membership",
          ),
        );
        return;
      }

      final paymentId =
          latestPayment.id ?? "";

      final pdfBytes =
      await FeeDetailsApiService
          .memberPaymentReceiptPdf(
          paymentId);

      emit(
        PdfDownloadedState(
          pdfBytes,
        ),
      );

    } catch (e) {

      emit(
        MemberFeeError(
          errorText(e),
        ),
      );
    }
  }

  /// On logout: the next user of this phone must not see this gym's data.
  void reset() {
    emit(MemberFeeInitial());
  }
}
