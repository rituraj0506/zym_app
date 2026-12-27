import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zymmanagement/network/app_error.dart';

import '../../../../../api_serves/active_member_api_service.dart';
import '../../../../../owner/models/inactive_member_response.dart';

import 'inactive_member_state.dart';

class InActiveMemberCubit
    extends Cubit<InActiveMemberState> {

  InActiveMemberCubit()
      : super(
    const InActiveMemberInitial(),
  );

  int _page = 1;

  bool _hasMore = true;

  bool _isFetching = false;

  InActiveMemberLoaded? _last;

  /// On logout: the next owner on this phone must not see this list.
  void reset() {
    _page = 1;
    _hasMore = true;
    _members.clear();
    _last = null;
    emit(const InActiveMemberInitial());
  }

  final List<MemberData> _members = [];

  List<MemberData> get members =>
      _members;

  Future<void> getINActiveMembers({
    bool isRefresh = false,
  }) async {

    try {

      /// PREVENT MULTIPLE API CALLS
      if (_isFetching) return;

      /// The old list is replaced only when the new one is here.
      final page = isRefresh ? 1 : _page;

      /// STOP IF NO MORE DATA
      if (!isRefresh && !_hasMore) return;

      _isFetching = true;

      /// FIRST LOADING
      if (page == 1) {

        emit(
          const InActiveMemberLoading(),
        );
      }

      /// PAGINATION LOADING
      else {

        emit(
          InActiveMemberPaginationLoading(
            List.from(_members),
          ),
        );
      }

      final response =
      await ActiveMemberApiService
          .getAllINActiveMembers(
        page: page,
      );

      final newMembers =
          response.data ?? [];

      if (page == 1) _members.clear();

      /// SAFE ADD (NO DUPLICATES)
      for (final member
      in newMembers) {

        final alreadyExists =
        _members.any(
              (e) =>
          e.id == member.id,
        );

        if (!alreadyExists) {

          _members.add(member);
        }
      }

      _hasMore =
          response.pagination
              ?.hasNextPage ??
              false;

      emit(
        _last = InActiveMemberLoaded(

          members: List.from(
            _members,
          ),

          hasMore: _hasMore,

          inactiveAfterDays:
          response
              .inactiveAfterDays ??
              0,

          total: response.pagination?.totalMembers,
        ),
      );

      /// NEXT PAGE
      if (_hasMore) {

        _page = page + 1;
      }

    } catch (e) {

      // A failed refresh keeps the list that was there.
      emit(
        _last ?? InActiveMemberError(
          errorText(e),
        ),
      );

    } finally {

      _isFetching = false;
    }
  }
}