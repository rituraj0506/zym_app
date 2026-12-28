import '../../../../models/member_login.dart';
import '../../../../models/member_response.dart';

abstract class MemberState {
  const MemberState();
}

/// INITIAL
class MemberInitial extends MemberState {
  const MemberInitial();
}

/// GET MEMBERS
class MemberLoading extends MemberState {
  const MemberLoading();
}

class MemberLoaded extends MemberState {
  final List<MemberData> members;

  final bool hasNextPage;

  final int currentPage;

  final bool isLoadingMore;

  /// All members of the gym (from the server's pagination); null if unknown.
  final int? total;

  /// Imported members who still need their login.
  final int loginNotShared;

  const MemberLoaded({
    required this.members,
    required this.hasNextPage,
    required this.currentPage,
    this.isLoadingMore = false,
    this.total,
    this.loginNotShared = 0,
  });

  MemberLoaded copyWith({
    List<MemberData>? members,
    bool? hasNextPage,
    int? currentPage,
    bool? isLoadingMore,
  }) {
    return MemberLoaded(
      members: members ?? this.members,
      hasNextPage: hasNextPage ?? this.hasNextPage,
      currentPage: currentPage ?? this.currentPage,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      total: total,
      loginNotShared: loginNotShared,
    );
  }
}

/// ADD MEMBER LOADING
class AddMemberLoading extends MemberState {
  const AddMemberLoading();
}

/// ADD MEMBER SUCCESS
class AddMemberSuccess extends MemberState {
  final String message;

  /// The login of a new member, to pass on; null after an edit.
  final MemberLogin? login;

  const AddMemberSuccess(this.message, {this.login});
}

/// The mobile number uses GymFlow already: ask the owner, then [add].
class KnownMemberFound extends MemberState {
  final Future<void> Function() add;
  const KnownMemberFound(this.add);
}

/// ERROR
class MemberError extends MemberState {
  final String message;

  const MemberError(this.message);
}