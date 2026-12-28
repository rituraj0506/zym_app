import 'dart:io';
import 'package:dio/dio.dart';
import 'package:zymmanagement/network/app_error.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zymmanagement/api_serves/member_api_services.dart';
import '../../../../models/member_response.dart';
import 'member_state.dart';

class MemberCubit extends Cubit<MemberState> {
  MemberCubit() : super(const MemberInitial());

  /// STORE ALL MEMBERS
  final List<MemberData> allMembers = [];

  /// PAGINATION
  int currentPage = 1;

  bool hasNextPage = true;

  bool isLoading = false;

  /// GET ALL MEMBERS
  Future<void> getAllMembers({
    bool isRefresh = false,
  }) async {
    if (isLoading) return;

    if (!hasNextPage && !isRefresh) {
      return;
    }

    isLoading = true;

    // The old list is replaced only when the new one is here.
    final page = state is MemberInitial || isRefresh ? 1 : currentPage;

    try {
      if (state is MemberInitial || isRefresh) {
        emit(const MemberLoading());
      } else if (state is MemberLoaded) {
        emit(
          (state as MemberLoaded).copyWith(
            isLoadingMore: true,
          ),
        );
      }

      final MembersResponseModel response =
      await MemberApiServices.getAllMembers(
        page: page,
      );

      final List<MemberData> newMembers =
          response.data;

      if (page == 1) allMembers.clear();
      allMembers.addAll(newMembers);

      hasNextPage =
          response.pagination?.hasNextPage ?? false;

      if (hasNextPage) {
        currentPage = page + 1;
      }

      emit(
        MemberLoaded(
          members: List<MemberData>.from(allMembers),
          hasNextPage: hasNextPage,
          currentPage: currentPage,
          isLoadingMore: false,
          total: response.pagination?.totalMembers,
          loginNotShared: response.pagination?.loginNotShared ?? 0,
        ),
      );
    } catch (e) {
      final errorMessage = errorText(e);

      emit(
        MemberError(
          errorMessage,
        ),
      );
    } finally {
      isLoading = false;
    }
  }

  /// REFRESH MEMBERS
  Future<void> refreshMembers() async {
    await getAllMembers(
      isRefresh: true,
    );
  }

  /// ADD MEMBER
  Future<void> addMember({
    required String name,
    required String age,
    required String mobNo,
    required String aadhaarNo,
    required String email,
    required String planId,
    required String paymentMode,
    required File? profilePhoto,
    bool isExistingMember = false,
    String? customExpiryDate,
    String? joiningDate,
  }) {
    final fields = <String, dynamic>{
        "name": name,
        "age": age,
        "mobNo": mobNo,
        "aadhaarNo": aadhaarNo,
        "email": email,
        if (planId.isNotEmpty) "planId": planId,
        "paymentMode": paymentMode,
        if (isExistingMember) ...{
          "isExistingMember": "true",
          "customExpiryDate": ?customExpiryDate,
          "joiningDate": ?joiningDate,
        },

        // PHOTO (disabled, see PHOTOS.md): the server refuses files now.
        // if (profilePhoto != null)
        // "profilePhoto": await MultipartFile.fromFile(
        // profilePhoto.path,
        // filename: profilePhoto.path.split("/").last,
        // ),
      };
    return _sendNewMember(fields);
  }

  Future<void> _sendNewMember(Map<String, dynamic> fields) async {
    try {
      emit(const AddMemberLoading());

      final (message, login) =
      await MemberApiServices.addMember(
        formData: FormData.fromMap(fields),
      );

      emit(
        AddMemberSuccess(message, login: login),
      );

      /// REFRESH MEMBER LIST
      await refreshMembers();
    } on KnownLogin {
      emit(KnownMemberFound(() => _sendNewMember({...fields, "confirmKnown": "true"})));
    } catch (e) {
      final errorMessage = errorText(e);

      emit(
        MemberError(
          errorMessage,
        ),
      );
    }
  }


  Future<void> updateMember({
    required String memberId,
    required String name,
    required String age,
    required String mobNo,
    required String aadhaarNo,
    required String email,
    required String planId,
    File? profilePhoto,
    String? customExpiryDate,
  }) async {

    try {

      emit(const AddMemberLoading());

      FormData formData = FormData.fromMap({

        "name": name,
        "age": age,
        "mobNo": mobNo,
        "aadhaarNo": aadhaarNo,
        "email": email,
        "planId": planId,
        "customExpiryDate": ?customExpiryDate,

        // PHOTO (disabled, see PHOTOS.md): the server refuses files now.
        // if (profilePhoto != null)
        // "profilePhoto": await MultipartFile.fromFile(
        // profilePhoto.path,
        // filename:
        // profilePhoto.path.split("/").last,
        // ),
      });

      final message =
      await MemberApiServices.updateMember(
        memberId: memberId,
        formData: formData,
      );

      emit(
        AddMemberSuccess(message),
      );

      await refreshMembers();

    } catch (e) {

      final errorMessage = errorText(e);

      emit(
        MemberError(
          errorMessage,
        ),
      );
    }
  }

  void clearMembers() {

    allMembers.clear();

    currentPage = 1;

    hasNextPage = true;

    isLoading = false;

    emit(const MemberInitial());
  }

}