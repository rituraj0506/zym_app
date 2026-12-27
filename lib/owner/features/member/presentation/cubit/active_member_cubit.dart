import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zymmanagement/network/app_error.dart';

import '../../../../../api_serves/active_member_api_service.dart';
import '../../../../../owner/models/active_member_response.dart';

import 'active_member_state.dart';

class ActiveMemberCubit
    extends Cubit<ActiveMemberState> {

  ActiveMemberCubit()
      : super(
    const ActiveMemberInitial(),
  );

  int _page = 1;

  bool _hasMore = true;

  bool _isFetching = false;

  ActiveMemberLoaded? _last;

  /// On logout: the next owner on this phone must not see this list.
  void reset() {
    _page = 1;
    _hasMore = true;
    _members.clear();
    _last = null;
    emit(const ActiveMemberInitial());
  }

  final List<MemberData> _members = [];

  List<MemberData> get members =>
      _members;

  Future<void> getActiveMembers({
    bool isRefresh = false,
  }) async {

    try {

      /// PREVENT MULTIPLE CALLS
      if (_isFetching) return;

      /// The old list is replaced only when the new one is here.
      final page = isRefresh ? 1 : _page;

      /// STOP IF NO MORE DATA
      if (!isRefresh && !_hasMore) return;

      _isFetching = true;

      /// FIRST PAGE LOADING
      if (page == 1) {

        emit(
          const ActiveMemberLoading(),
        );
      }

      /// PAGINATION LOADING
      else {

        emit(
          ActiveMemberPaginationLoading(
            List.from(_members),
          ),
        );
      }

      final response =
      await ActiveMemberApiService
          .getAllActiveMembers(
        page: page,
      );

      final newMembers =
          response.data ?? [];

      if (page == 1) _members.clear();

      /// DUPLICATE SAFE ADD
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
        _last = ActiveMemberLoaded(
          members: List.from(
            _members,
          ),
          hasMore: _hasMore,
          total: response.pagination?.totalMembers,
        ),
      );

      if (_hasMore) {

        _page = page + 1;
      }

    } catch (e) {

      // A failed refresh keeps the list that was there.
      emit(
        _last ?? ActiveMemberError(
          errorText(e),
        ),
      );

    } finally {

      _isFetching = false;
    }
  }
}