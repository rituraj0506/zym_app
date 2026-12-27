import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shimmer/shimmer.dart';

import '../../../../../theme/app_colors.dart';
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
    setState(() {}); // shows / hides the clear button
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
    searchController.clear();
    FocusScope.of(context).unfocus();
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
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _header(),
                        const SizedBox(height: 16),
                        _searchField(),
                        const SizedBox(height: 14),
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
                      color: AppColors.primary,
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
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Members',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              BlocBuilder<MemberCubit, MemberState>(
                buildWhen: (_, s) => s is MemberLoaded,
                builder: (context, state) {
                  final total = state is MemberLoaded ? state.total : null;
                  return Text(
                    total == null
                        ? 'Everyone in your gym'
                        : '$total ${total == 1 ? 'member' : 'members'}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        IconButton.outlined(
          tooltip: 'Import from Excel',
          onPressed: () => _openAndRefresh(const ImportMembersPage()),
          icon: const Icon(Icons.upload_file_rounded, size: 20),
          color: AppColors.primary,
          style: IconButton.styleFrom(
            side: const BorderSide(color: AppColors.border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
          onPressed: _openAddMember,
          icon: const Icon(Icons.add_rounded, size: 19),
          label: const Text(
            'Add member',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _searchField() {
    return TextField(
      controller: searchController,
      onChanged: _onSearchChanged,
      textInputAction: TextInputAction.search,
      style: const TextStyle(fontSize: 14.5),
      decoration: InputDecoration(
        hintText: 'Search by name or mobile number',
        hintStyle: const TextStyle(color: AppColors.hint, fontSize: 14),
        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.hint),
        suffixIcon: searchController.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                onPressed: _clearSearch,
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border.withValues(alpha: .9)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
        ),
      ),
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
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openAndRefresh(const ShareLoginsPage()),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const Icon(Icons.key_rounded, size: 18, color: AppColors.primaryDark),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    waiting == 1 ? '1 member needs a login' : '$waiting members need a login',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
                const Text(
                  'Share',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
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
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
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
          if (state is SearchMemberLoading) return _loadingList(isTablet);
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
              empty: _emptyView(
                icon: Icons.search_off_rounded,
                title: 'No members found',
                message:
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
              empty: _emptyView(
                icon: Icons.groups_outlined,
                title: 'No members yet',
                message:
                    'Add your first member, or bring your whole list from Excel with the file button above.',
                actionLabel: 'Add member',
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
          return _loadingList(isTablet);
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
              empty: _emptyView(
                icon: Icons.event_available_outlined,
                title: 'No active members',
                message: 'Members with a running plan show here.',
              ),
            );
          }
          if (state is ActiveMemberError) {
            return _errorView(state.message, () => _refreshTab(1));
          }
          return _loadingList(isTablet);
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
            empty: _emptyView(
              icon: Icons.emoji_events_outlined,
              title: 'Everyone is visiting',
              message: 'No active member has been away for long.',
            ),
          );
        }
        if (state is InActiveMemberError) {
          return _errorView(state.message, () => _refreshTab(2));
        }
        return _loadingList(isTablet);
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
    if (members.isEmpty) {
      // Still scrollable, so pull-to-refresh works on an empty list.
      return LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(height: c.maxHeight, child: empty),
        ),
      );
    }

    final extra = (header != null ? 1 : 0);
    return ListView.separated(
      controller: scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 110),
      itemCount: members.length + extra + (isLoadingMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (header != null && index == 0) {
          return Text(
            header,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          );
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

    void openProfile() => MemberProfileSheet.show(context, member: member);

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
      onEdit: () async {
        final memberCubit = context.read<MemberCubit>();
        final updated = await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => AddMemberPage(member: member)),
        );
        if (updated == true) memberCubit.getAllMembers(isRefresh: true);
      },
      onDownloadPdf: member.hasReceipt
          ? () => context.read<MemberFeeCubit>().downloadLatestReceiptPdf(
              member.id,
            )
          : null,
    );
  }

  // ---------------------------------------------------------------- states

  Widget _loadingList(bool isTablet) {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 110),
      itemCount: 8,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, _) => Shimmer.fromColors(
        baseColor: const Color(0xFFE9EAF0),
        highlightColor: const Color(0xFFF6F7FA),
        child: Container(
          height: 70,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const CircleAvatar(radius: 22, backgroundColor: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(height: 12, width: 130, color: Colors.white),
                    const SizedBox(height: 8),
                    Container(height: 10, width: 190, color: Colors.white),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyView({
    required IconData icon,
    required String title,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 64,
              width: 64,
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.primary, size: 30),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(actionLabel),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _errorView(String message, VoidCallback onRetry) {
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: c.maxHeight,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.cloud_off_rounded,
                    size: 44,
                    color: AppColors.hint,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Could not load members',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: onRetry,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- receipt

  Future<void> _onReceiptState(
    BuildContext context,
    MemberFeeState state,
  ) async {
    if (state is MemberFeeLoading) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Preparing the receipt...')));
    }
    if (state is PdfDownloadedState) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await showReceiptFromBytes(context, state.pdfBytes);
      return;
    }
    if (state is MemberFeeError) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(state.message)));
    }
  }
}
