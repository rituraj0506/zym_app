import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zymmanagement/network/app_error.dart';
import '../../../../../api_serves/plan_api_services.dart';
import 'plan_state.dart';

class PlanCubit extends Cubit<PlanState> {

  PlanCubit() : super(PlanInitial());

  /// =========================
  /// CREATE PLAN
  /// =========================

  Future<void> createPlan({
    required String planName,
    required int durationInMonths,
    required int price,
    required String description,
  }) async {

    emit(PlanCreateLoading());

    try {

      final message =
      await PlanApiServices.createPlan(
        planName: planName,
        durationInMonths: durationInMonths,
        price: price,
        description: description,
      );

      emit(
        PlanCreateSuccess(message),
      );

    } catch (e) {

      emit(
        PlanCreateError(
          errorText(e),
        ),
      );
    }
  }

  /// =========================
  /// GET ALL PLANS
  /// =========================

  Future<void> getAllPlans() async {

    emit(PlanDetailsLoading());

    try {

      final plans =
      await PlanApiServices.gymProfileData();

      emit(
        PlanDetailsLoaded(plans),
      );

    } catch (e) {

      emit(
        PlanDetailsError(
          errorText(e),
        ),
      );
    }
  }

  /// =========================
  /// UPDATE PLAN
  /// =========================

  Future<void> updatePlan({
    required String id,
    required String planName,
    required int durationInMonths,
    required int price,
    required String description,
  }) async {

    emit(PlanUpdateLoading());

    try {

      final message =
      await PlanApiServices.updatePlan(
        id: id,
        planName: planName,
        durationInMonths:
        durationInMonths,
        price: price,
        description: description,
      );

      emit(
        PlanUpdateSuccess(message),
      );

    } catch (e) {

      emit(
        PlanUpdateError(
          errorText(e),
        ),
      );
    }
  }

  /// =========================
  /// STOP OFFERING A PLAN, OR OFFER IT AGAIN
  /// =========================

  Future<void> disablePlan({required String id}) =>
      _offer(() => PlanApiServices.disablePlan(id: id));

  Future<void> enablePlan({required String id}) =>
      _offer(() => PlanApiServices.enablePlan(id: id));

  Future<void> _offer(Future<String> Function() change) async {

    emit(PlanOfferLoading());

    try {

      final message = await change();

      emit(
        PlanOfferSuccess(message),
      );

      await getAllPlans();

    } catch (e) {

      emit(
        PlanOfferError(
          errorText(e),
        ),
      );
    }
  }

  /// On logout: the next user of this phone must not see this gym's data.
  void reset() {
    emit(PlanInitial());
  }
}
