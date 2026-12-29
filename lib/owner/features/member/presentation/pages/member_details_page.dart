import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../widgets/ui.dart';
import '../../../../models/member_response.dart';
import '../../../fee/cubit/member_fee_cubit.dart';
import '../../../fee/cubit/member_fee_state.dart';
import '../../../fee/presentation/widgets/receipt_share_sheet.dart';
import '../cubit/active_member_cubit.dart';
import '../cubit/active_member_state.dart';
import '../cubit/inactive_member_cubit.dart';
import '../cubit/inactive_member_state.dart';
import '../cubit/member_cubit.dart';
import '../cubit/member_state.dart';
import '../cubit/search_member_cubit.dart';
import '../cubit/search_member_state.dart';
import '../../../../widgets/segmented_tabs.dart';
import 'add_member_page.dart';
import 'import_members_page.dart';
import 'member_profile_sheet.dart';
import 'member_tile.dart';
import 'share_logins_page.dart';

/// Owner's Members tab: search, All / Active / Not visiting with counts,
/// and a compact list with quick call and WhatsApp.
class MemberDetailsPage extends StatefulWidget {
  const MemberDetailsPage({super.key});

  @override
  State<MemberDetailsPage> createState() => _MemberDetailsPageState();
}

class _MemberDetailsPageState extends State<MemberDetailsPage> {
  int selectedTab = 0;
  bool isSearching = false;
  Timer? _debounce;

  final ScrollController scrollController = ScrollController();
  final TextEditingController searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MemberCubit>().getAllMembers();
      // Counts for the other tabs show once they are loaded.
      context.read<ActiveMemberCubit>().getActiveMembers(isRefresh: true);
      context.read<InActiveMemberCubit>().getINActiveMembers(isRefresh: true);
    });
    scrollController.addListener(_paginationListener);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    searchController.dispose();
    scrollController.dispose();
    super.dispose();
  }

  void _paginationListener() {
    if (isSearching || !scrollController.hasClients) return;
    final pos = scrollController.position;
    if (pos.pixels < pos.maxScrollExtent - 200) return;

    if (selectedTab == 0) {
      context.read<MemberCubit>().getAllMembers();
    } else if (selectedTab == 1) {
      context.read<ActiveMemberCubit>().getActiveMembers();
    } else {
      context.read<InActiveMemberCubit>().getINActiveMembers();
    }
  }

  Future<void> _refreshTab(int index) async {
    if (index == 0) {
      await context.read<MemberCubit>().refreshMembers();
    } else if (index == 1) {
      await context.read<ActiveMemberCubit>().getActiveMembers(isRefresh: true);
    } else {
      await context.read<InActiveMemberCubit>().getINActiveMembers(
        isRefresh: true,
      );
    }
  }

  void _selectTab(int index) {
    if (index == selectedTab) return;
    setState(() => selectedTab = index);
    if (scrollController.hasClients) scrollController.jumpTo(0);
    _refreshTab(index);
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      if (value.trim().isEmpty) {
        setState(() => isSearching = false);
        return;
      }
      setState(() => isSearching = true);
      context.read<SearchMemberCubit>().searchMembers(keyword: value.trim());
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    setState(() => isSearching = false);
  }

  Future<void> _openAddMember() async {
    final memberCubit = context.read<MemberCubit>();
    final added = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddMemberPage()),
    );
    if (added == true) memberCubit.getAllMembers(isRefresh: true);
  }

  /// Import and "Share logins": both change the list and the counts.
  Future<void> _openAndRefresh(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (!mounted) return;
    context.read<MemberCubit>().refreshMembers();
    context.read<ActiveMemberCubit>().getActiveMembers(isRefresh: true);
    context.read<InActiveMemberCubit>().getINActiveMembers(isRefresh: true);
  }

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.of(context).size.width > 700;

    return BlocListener<MemberFeeCubit, MemberFeeState>(
      listener: _onReceiptState,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.l, AppGap.page, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _header(),
                        const SizedBox(height: AppGap.l),
                        AppSearchField(
                          controller: searchController,
                          hint: 'Search by name or mobile number',
                          onChanged: _onSearchChanged,
                          onClear: _clearSearch,
                        ),
                        const SizedBox(height: AppGap.m),
                        if (!isSearching) _segments(),
                        if (!isSearching && selectedTab == 0) _loginsBanner(),
                        if (!isSearching && selectedTab == 2)
                          _notVisitingNote(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () => isSearching
                          ? context.read<SearchMemberCubit>().searchMembers(
                              keyword: searchController.text.trim(),
                            )
                          : _refreshTab(selectedTab),
                      child: _buildBody(isTablet),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- header

  Widget _header() {
    return BlocBuilder<MemberCubit, MemberState>(
      buildWhen: (_, s) => s is MemberLoaded,
      builder: (context, state) {
        final total = state is MemberLoaded ? state.total : null;
        return PageHeader(
          'Members',
          detail: total == null
              ? 'Everyone in your gym'
              : '$total ${total == 1 ? 'member' : 'members'}',
          actions: [
            IconButton.outlined(
              tooltip: 'Import from Excel',
              onPressed: () => _openAndRefresh(const ImportMembersPage()),
              icon: const Icon(Icons.upload_file_rounded, size: 20),
              color: AppColors.primary,
              style: IconButton.styleFrom(
                backgroundColor: AppColors.card,
                minimumSize: const Size(44, 44),
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.field)),
              ),
            ),
            AppButton('Add member', icon: Icons.add_rounded, wide: false, onPressed: () {
              _openAddMember();
            }),
          ],
        );
      },
    );
  }

  Widget _segments() {
    final memberTotal = context.select<MemberCubit, int?>(
      (c) => c.state is MemberLoaded ? (c.state as MemberLoaded).total : null,
    );
    final activeTotal = context.select<ActiveMemberCubit, int?>(
      (c) => c.state is ActiveMemberLoaded
          ? (c.state as ActiveMemberLoaded).total
          : null,
    );
    final inactiveTotal = context.select<InActiveMemberCubit, int?>(
      (c) => c.state is InActiveMemberLoaded
          ? (c.state as InActiveMemberLoaded).total
          : null,
    );

    return SegmentedTabs(
      items: [
        SegmentItem('All', memberTotal),
        SegmentItem('Active', activeTotal),
        SegmentItem('Not visiting', inactiveTotal),
      ],
      selected: selectedTab,
      onChanged: _selectTab,
    );
  }

  /// Imported members can't log in until they get their login.
  Widget _loginsBanner() {
    final waiting = context.select<MemberCubit, int>(
      (c) => c.state is MemberLoaded ? (c.state as MemberLoaded).loginNotShared : 0,
    );
    if (waiting == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(AppRadius.field),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openAndRefresh(const ShareLoginsPage()),
          child: Padding(
            padding: const EdgeInsets.all(AppGap.m),
            child: Row(
              children: [
                const Icon(Icons.key_rounded, size: 18, color: AppColors.primaryDark),
                const SizedBox(width: AppGap.s),
                Expanded(
                  child: Text(
                    waiting == 1 ? '1 member needs a login' : '$waiting members need a login',
                    style: AppText.detail.copyWith(color: AppColors.primaryDark),
                  ),
                ),
                Text(
                  'Share',
                  style: AppText.detail
                      .copyWith(color: AppColors.primaryDark, fontWeight: FontWeight.w700),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.primaryDark),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _notVisitingNote() {
    return BlocBuilder<InActiveMemberCubit, InActiveMemberState>(
      builder: (context, state) {
        final days = state is InActiveMemberLoaded
            ? state.inactiveAfterDays
            : 0;
        if (days <= 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 15,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Active members with no check-in in the last $days days.',
                  style: AppText.detail,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------- body

  Widget _buildBody(bool isTablet) {
    if (isSearching) {
      return BlocBuilder<SearchMemberCubit, SearchMemberState>(
        builder: (context, state) {
          if (state is SearchMemberLoading) return const LoadingList(rowHeight: 112);
          if (state is SearchMemberError) {
            return _errorView(
              state.message,
              () => context.read<SearchMemberCubit>().searchMembers(
                keyword: searchController.text.trim(),
              ),
            );
          }
          if (state is SearchMemberLoaded) {
            final found = state.response.data ?? [];
            return _memberList(
              members: found,
              isTablet: isTablet,
              isLoadingMore: false,
              header: found.isEmpty
                  ? null
                  : '${found.length} ${found.length == 1 ? 'result' : 'results'}',
              empty: EmptyView(
                icon: Icons.search_off_rounded,
                title: 'No members found',
                text:
                    'Nothing matches "${searchController.text.trim()}". Try another name or number.',
              ),
            );
          }
          return const SizedBox.shrink();
        },
      );
    }

    if (selectedTab == 0) {
      return BlocBuilder<MemberCubit, MemberState>(
        // Add / edit member use this cubit too; their states are not for the list.
        buildWhen: (_, s) =>
            s is MemberInitial ||
            s is MemberLoading ||
            s is MemberLoaded ||
            s is MemberError,
        builder: (context, state) {
          final cubit = context.read<MemberCubit>();
          if (state is MemberLoaded) {
            return _memberList(
              members: state.members,
              isTablet: isTablet,
              isLoadingMore: state.isLoadingMore,
              empty: EmptyView(
                icon: Icons.groups_outlined,
                title: 'No members yet',
                text:
                    'Add your first member, or bring your whole list from Excel with the file button above.',
                action: 'Add member',
                onAction: _openAddMember,
              ),
            );
          }
          if (state is MemberError) {
            // A failed add / edit must not hide the list that is already loaded.
            if (cubit.allMembers.isNotEmpty) {
              return _memberList(
                members: cubit.allMembers,
                isTablet: isTablet,
                isLoadingMore: false,
                empty: const SizedBox.shrink(),
              );
            }
            return _errorView(state.message, () => cubit.refreshMembers());
          }
          return const LoadingList(rowHeight: 112);
        },
      );
    }

    if (selectedTab == 1) {
      return BlocBuilder<ActiveMemberCubit, ActiveMemberState>(
        builder: (context, state) {
          if (state is ActiveMemberLoaded ||
              state is ActiveMemberPaginationLoading) {
            final members = state is ActiveMemberLoaded
                ? state.members
                : (state as ActiveMemberPaginationLoading).members;
            return _memberList(
              members: members,
              isTablet: isTablet,
              isLoadingMore: state is ActiveMemberPaginationLoading,
              empty: EmptyView(
                icon: Icons.event_available_outlined,
                title: 'No active members',
                text: 'Members with a running plan show here.',
              ),
            );
          }
          if (state is ActiveMemberError) {
            return _errorView(state.message, () => _refreshTab(1));
          }
          return const LoadingList(rowHeight: 112);
        },
      );
    }

    return BlocBuilder<InActiveMemberCubit, InActiveMemberState>(
      builder: (context, state) {
        if (state is InActiveMemberLoaded ||
            state is InActiveMemberPaginationLoading) {
          final members = state is InActiveMemberLoaded
              ? state.members
              : (state as InActiveMemberPaginationLoading).members;
          return _memberList(
            members: members,
            isTablet: isTablet,
            isLoadingMore: state is InActiveMemberPaginationLoading,
            showLastVisit: true,
            empty: EmptyView(
              icon: Icons.emoji_events_outlined,
              title: 'Everyone is visiting',
              text: 'No active member has been away for long.',
            ),
          );
        }
        if (state is InActiveMemberError) {
          return _errorView(state.message, () => _refreshTab(2));
        }
        return const LoadingList(rowHeight: 112);
      },
    );
  }

  Widget _memberList({
    required List<MemberData> members,
    required bool isTablet,
    required bool isLoadingMore,
    required Widget empty,
    bool showLastVisit = false,
    String? header,
  }) {
    if (members.isEmpty) return empty;

    final extra = (header != null ? 1 : 0);
    return ListView.separated(
      controller: scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppGap.page, 0, AppGap.page, 60),
      itemCount: members.length + extra + (isLoadingMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (header != null && index == 0) {
          return Text(header, style: AppText.detail);
        }
        final i = index - extra;
        if (i >= members.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: SizedBox(
                height: 24,
                width: 24,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            ),
          );
        }
        return _tile(members[i], isTablet, showLastVisit);
      },
    );
  }

  Widget _tile(MemberData member, bool isTablet, bool showLastVisit) {
    final name = member.name.trim().isNotEmpty
        ? member.name.trim()
        : (member.user?.name ?? '');
    final phone = member.mobNo.trim().isNotEmpty
        ? member.mobNo.trim()
        : (member.user?.mobNo ?? '');

    Future<void> edit() async {
      final memberCubit = context.read<MemberCubit>();
      final updated = await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => AddMemberPage(member: member)),
      );
      if (updated == true) memberCubit.getAllMembers(isRefresh: true);
    }

    void openProfile() =>
        MemberProfileSheet.show(context, member: member, onEdit: edit);

    return MemberTile(
      name: name,
      mobNo: phone,
      status: member.memberStatus,
      image: member.profilePhoto,
      planName: member.plan?.planName ??
          (member.isExistingMember ? 'Existing membership' : null),
      planMonths: member.plan?.durationInMonths,
      expiryDate: member.expiryDate,
      lastVisit: member.lastAttendanceDate,
      showLastVisit: showLastVisit,
      isTablet: isTablet,
      onTap: openProfile,
      onViewProfile: openProfile,
      onEdit: edit,
      onDownloadPdf: member.hasReceipt
          ? () => context.read<MemberFeeCubit>().downloadLatestReceiptPdf(
              member.id,
            )
          : null,
    );
  }

  Widget _errorView(String message, Future<void> Function() onRetry) =>
      ErrorView(message, title: 'Could not load members', onRetry: onRetry);

  // ---------------------------------------------------------------- receipt

  Future<void> _onReceiptState(
    BuildContext context,
    MemberFeeState state,
  ) async {
    if (state is MemberFeeLoading) {
      showAppMessage(context, 'Preparing the receipt...', working: true);
    }
    if (state is PdfDownloadedState) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await showReceiptFromBytes(context, state.pdfBytes);
      return;
    }
    if (state is MemberFeeError) {
      showAppMessage(context, state.message, failed: true);
    }
  }
}
