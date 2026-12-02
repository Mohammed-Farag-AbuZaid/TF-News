// lib/pages/home_page.dart
// Home — TF Calm Alabaster & Fjord Slate observatory for TF News (news.tfunions.com).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:tf_news/authentication/admissions_models.dart';
import 'package:tf_news/authentication/admissions_repository.dart';
import 'package:tf_news/authentication/authentication_repository.dart';
import 'package:tf_news/authentication/login_controller.dart';
import 'package:tf_news/authentication/login_screen.dart';
import 'package:tf_news/authentication/user_controller.dart';
import 'package:tf_news/data/community_intelligence_service.dart';
import 'package:tf_news/data/opportunity.dart';
import 'package:tf_news/pages/widgets.dart';
import 'package:tf_news/utils/ui/tf_minimal.dart';
import 'package:tf_news/utils/ui/tf_ui.dart'
    show tfSidePadding, TfBreakpoints, Pulse, SkeletonBox;

// ---------------------------------------------------------------------------
// Data bundle
// ---------------------------------------------------------------------------

class _Feed {
  final Map<String, int> bySection;
  final List<Opportunity> allOpen;
  final List<Opportunity> closing;
  final List<Opportunity> mustKnow;
  final List<Opportunity> all;

  const _Feed({
    this.bySection = const {},
    this.allOpen = const [],
    this.closing = const [],
    this.mustKnow = const [],
    this.all = const [],
  });
}

Future<_Feed> _loadFeed() async {
  final all = await OpportunityRepository().fetchAllOpportunities(
    forceRefresh: true,
  );
  final now = DateTime.now();
  final open = all.where((o) => o.isOpenAt(now)).toList();

  final counts = <String, int>{};
  for (final o in open) {
    counts[o.section] = (counts[o.section] ?? 0) + 1;
  }

  final closing = open.where((o) => o.deadline != null).toList()
    ..sort((a, b) => a.deadline!.compareTo(b.deadline!));

  final must = open.where((o) => o.mustKnow).toList()
    ..sort((a, b) => b.ratingCount.compareTo(a.ratingCount));

  final sortedOpen = List<Opportunity>.from(open)
    ..sort((a, b) {
      if (a.deadline != null && b.deadline != null) {
        return a.deadline!.compareTo(b.deadline!);
      }
      if (a.deadline != null) return -1;
      if (b.deadline != null) return 1;
      return b.ratingCount.compareTo(a.ratingCount);
    });

  return _Feed(
    bySection: counts,
    allOpen: sortedOpen,
    closing: closing,
    mustKnow: must,
    all: all,
  );
}

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<_Feed>? _future;
  _Feed _feed = const _Feed();
  bool _loading = true;
  Object? _error;

  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _query = '';
  String _liveTab = 'closing';

  List<CalendarProgram> _calendar = const [];
  List<University> _universities = const [];
  bool _unisLoading = false;
  bool _unisLoaded = false;

  @override
  void initState() {
    super.initState();
    _retry();
    _loadCalendarPreview();
  }

  void _loadCalendarPreview() {
    CommunityIntelligenceService.loadCalendar().then((list) {
      if (!mounted) return;
      setState(() => _calendar = list);
    }).catchError((_) {});
  }

  void _ensureUniversitiesLoaded() {
    if (_unisLoaded || _unisLoading) return;
    _unisLoading = true;
    AdmissionsRepository().getUniversities().then((list) {
      if (!mounted) return;
      setState(() {
        _universities = list;
        _unisLoaded = true;
        _unisLoading = false;
      });
    }).catchError((_) {
      if (!mounted) return;
      setState(() => _unisLoading = false);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _retry() {
    setState(() {
      _loading = true;
      _error = null;
    });
    final f = _loadFeed();
    _future = f;
    f.then((feed) {
      if (!mounted || _future != f) return;
      setState(() {
        _feed = feed;
        _loading = false;
        if (_liveTab == 'closing' && feed.closing.isEmpty && feed.allOpen.isNotEmpty) {
          _liveTab = 'open';
        }
      });
    }).catchError((Object e) {
      if (!mounted || _future != f) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    });
  }

  List<Opportunity> _matches() {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return _feed.all.where((o) {
      return o.title.toLowerCase().contains(q) ||
          o.shortDescription.toLowerCase().contains(q) ||
          o.category.toLowerCase().contains(q) ||
          o.topic.toLowerCase().contains(q) ||
          o.section.toLowerCase().contains(q);
    }).toList();
  }

  List<CalendarProgram> _calendarMatches() {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return _calendar.where((p) {
      return p.name.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          p.prepTriggerMonth.toLowerCase().contains(q);
    }).toList();
  }

  List<University> _universityMatches() {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty || _universities.isEmpty) return const [];
    return _universities.where((u) {
      return u.name.toLowerCase().contains(q) ||
          u.country.toLowerCase().contains(q) ||
          u.region.toLowerCase().contains(q);
    }).take(8).toList();
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches();
    final calMatches = _calendarMatches();
    final uniMatches = _universityMatches();

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.slash): () {
          if (!_searchFocus.hasFocus) {
            _searchFocus.requestFocus();
          }
        },
      },
      child: Focus(
        autofocus: false,
        child: Scaffold(
          backgroundColor: tfCanvas,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, c) {
                final small = c.maxWidth < TfBreakpoints.mobile;
                final pad = small ? 16.0 : tfSidePadding(c.maxWidth) + 8;
                final wide = c.maxWidth >= 900;
                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: _masthead(pad, small, wide),
                    ),
                    SliverToBoxAdapter(
                      child: _heroStage(pad, small, wide),
                    ),
                    SliverToBoxAdapter(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1120),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(pad, small ? 8 : 12, pad, 56),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_error != null && _query.trim().isNotEmpty)
                                  _ErrorBanner(onRetry: _retry),
                                if (_query.trim().isNotEmpty)
                                  _searchResultsPanel(matches, calMatches, uniMatches)
                                else ...[
                                  if (_error != null) _ErrorBanner(onRetry: _retry),
                                  _liveNowSection(small, wide),
                                  const SizedBox(height: 28),
                                  _directoryIndexSection(small, wide),
                                  const SizedBox(height: 24),
                                  _ecosystemStrip(small, wide),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ── Full-width Masthead ────────────────────────────────────────────────────

  // ── Compact Inline Account & Brand Controls (No heavy top bar) ────────────

  void _openAuth(bool register) {
    final c = Get.isRegistered<LoginController>()
        ? Get.find<LoginController>()
        : Get.put(LoginController());
    c.isRegisterMode.value = register;
    Get.to(() => const LoginScreen());
  }

  Widget _masthead(double pad, bool small, bool wide) {
    final navItems = [
      ('Admissions', '/study', false),
      ('Programs', '/study/programs', false),
      ('Deadlines', '/bulletins', false),
      ('Prep Calendar', '/calendar', false),
      ('Ask Advisor', '/advisor', true),
      ('Directories', '/directories', false),
    ];

    final brand = InkWell(
      onTap: () => Get.offAllNamed('/'),
      borderRadius: BorderRadius.circular(8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tfNavy,
              borderRadius: BorderRadius.circular(7),
            ),
            child: const Text(
              'TF',
              style: TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
              ),
            ),
          ),
          const SizedBox(width: 9),
          const Text(
            'TF News',
            style: TextStyle(
              fontFamily: 'Bricolage Grotesque',
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: tfInk,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
    );

    final auth = Obx(() {
      final u = UserController.instance.user.value;
      final fbUser = AuthenticationRepository.instance.authUser;
      final rawName = u.firstName.trim().isNotEmpty
          ? u.firstName.trim()
          : (fbUser?.displayName?.trim().split(' ').first ??
              fbUser?.email?.split('@').first ??
              '');
      if (rawName.isEmpty) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () => _openAuth(false),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: small ? 10 : 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: tfPaper,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: tfHair),
                ),
                child: const Text(
                  'Sign in',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: tfInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => _openAuth(true),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: small ? 11 : 13,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: tfNavy,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Create account',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        );
      }

      return PopupMenuButton<String>(
        tooltip: 'Account options',
        color: tfPaper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: tfHair),
        ),
        onSelected: (value) async {
          if (value == 'switch') {
            _openAuth(false);
          } else if (value == 'create') {
            _openAuth(true);
          } else if (value == 'signout') {
            await AuthenticationRepository.instance.logout();
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'switch', child: Text('Switch account')),
          PopupMenuItem(value: 'create', child: Text('Create new account')),
          PopupMenuDivider(),
          PopupMenuItem(
            value: 'signout',
            child: Text(
              'Sign out',
              style: TextStyle(color: tfUrgent, fontWeight: FontWeight.w600),
            ),
          ),
        ],
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: tfTealSoft,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: tfTealBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.person_outline_rounded, size: 14, color: tfGood),
              const SizedBox(width: 5),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: small ? 120 : 180),
                child: Text(
                  'Scholar · $rawName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: tfGood,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 3),
              const Icon(Icons.expand_more_rounded, size: 16, color: tfGood),
            ],
          ),
        ),
      );
    });

    Widget navRow() {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < navItems.length; i++) ...[
              if (i > 0) SizedBox(width: wide ? 4 : 6),
              _navLink(
                navItems[i].$1,
                navItems[i].$2,
                highlight: navItems[i].$3,
              ),
            ],
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: tfPaper,
        border: Border(bottom: BorderSide(color: tfHair)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: pad,
              vertical: wide ? 12 : 10,
            ),
            child: wide
                ? Row(
                    children: [
                      brand,
                      const SizedBox(width: 24),
                      Expanded(child: navRow()),
                      const SizedBox(width: 16),
                      auth,
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          brand,
                          const Spacer(),
                          auth,
                        ],
                      ),
                      const SizedBox(height: 10),
                      navRow(),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _navLink(String label, String route, {bool highlight = false}) {
    return InkWell(
      onTap: () => Get.toNamed(route),
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: highlight
            ? BoxDecoration(
                color: tfTealSoft,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: tfTealBorder),
              )
            : null,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: highlight ? tfGood : tfInk,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  // ── 7:5 Asymmetric Split Hero ─────────────────────────────────────────────

  Widget _heroStage(double pad, bool small, bool wide) {
    final now = DateTime.now();
    final upcoming = CommunityIntelligenceService.upcomingPrepPrograms(
      _calendar,
      now,
      limit: 5,
    );
    final nextMonthLabel = upcoming.isNotEmpty && upcoming.first.prepTriggerMonth.isNotEmpty
        ? upcoming.first.prepTriggerMonth
        : 'this month';

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Verified scholarships, live deadlines, and Egyptian student playbooks.',
          style: TextStyle(
            fontFamily: 'Bricolage Grotesque',
            fontSize: small ? 28 : 42,
            fontWeight: FontWeight.w700,
            color: tfInk,
            letterSpacing: -1.1,
            height: 1.08,
          ),
        ),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: const Text(
            'Track active opportunities and when to start preparing, compare 1,500+ international admission routes, and query 118,432 verified Arabic & English community notes for real requirements and pitfalls.',
            style: TextStyle(
              fontSize: 15.5,
              color: tfMuted,
              height: 1.6,
            ),
          ),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _searchCtrl,
          focusNode: _searchFocus,
          onChanged: (v) {
            if (v.trim().isNotEmpty) {
              _ensureUniversitiesLoaded();
            }
            setState(() => _query = v);
          },
          onSubmitted: (v) {
            final t = v.trim();
            if (t.isNotEmpty && _matches().isEmpty && _calendarMatches().isEmpty) {
              Get.toNamed('/advisor', arguments: t);
            }
          },
          style: const TextStyle(
            fontSize: 14.5,
            color: tfInk,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: 'Search scholarships, universities, prep calendar, internships...',
            hintStyle: const TextStyle(fontSize: 14, color: tfMuted),
            prefixIcon: const Icon(Icons.search_rounded, size: 19, color: tfMuted),
            suffixIcon: _query.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: tfTile,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: const Color(0xFFDCD9D0)),
                          ),
                          child: const Text(
                            '/',
                            style: TextStyle(
                              fontFamily: 'JetBrains Mono',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: tfMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close_rounded, size: 17, color: tfMuted),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    },
                  ),
            filled: true,
            fillColor: tfPaper,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: tfHair),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: tfHair),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: tfAccent, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ElevatedButton.icon(
              onPressed: () => Get.toNamed('/advisor'),
              icon: const Icon(Icons.auto_awesome_outlined, size: 17),
              label: const Text('Ask Bilingual AI Advisor'),
              style: ElevatedButton.styleFrom(
                backgroundColor: tfNavy,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => Get.toNamed('/bulletins'),
              icon: const Icon(Icons.schedule_outlined, size: 17),
              label: const Text('Browse Deadlines'),
              style: OutlinedButton.styleFrom(
                backgroundColor: tfPaper,
                foregroundColor: tfInk,
                side: const BorderSide(color: tfHair),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: () => Get.toNamed('/study'),
              child: const Text(
                '1,500+ Admissions →',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: tfAccent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          _loading
              ? 'Syncing live listings · ${_calendar.isEmpty ? 40 : _calendar.length} yearly prep peaks · 118,432 community posts indexed'
              : '${_feed.allOpen.length} open now · ${_feed.closing.length} closing soon · ${_calendar.isEmpty ? 40 : _calendar.length} yearly prep peaks · 118,432 posts indexed',
          style: const TextStyle(
            fontFamily: 'JetBrains Mono',
            fontSize: 12,
            color: tfMuted,
          ),
        ),
      ],
    );

    final quickPrompts = [
      (
        'EN',
        false,
        'Compare Chevening, Fulbright Egypt, and Onsi Sawiris timelines from Egypt',
        'Compare Chevening, Fulbright Egypt, and Onsi Sawiris scholarship timelines and eligibility for an Egyptian applicant.',
      ),
      (
        'AR',
        true,
        'أهم أخطاء الطلاب المصريين في التقديم على المنح والقبول الجامعي',
        'ما هي أهم أخطاء الطلاب المصريين في التقديم على المنح والقبول الجامعي وكيف أتجنبها؟',
      ),
      (
        'EN',
        false,
        'Which scholarships open preparation around $nextMonthLabel & what to prepare early?',
        'Which major scholarships for Egyptian students start preparation around $nextMonthLabel, and what documents and language scores should I prepare first?',
      ),
    ];

    final right = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tfPaper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tfHair),
        boxShadow: const [
          BoxShadow(color: Color(0x0A161A22), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Ask in Arabic or English',
                  style: TextStyle(
                    fontFamily: 'Bricolage Grotesque',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: tfInk,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: tfTealSoft,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: tfTealBorder),
                ),
                child: const Text(
                  '4-Tier RAG',
                  style: TextStyle(
                    fontFamily: 'JetBrains Mono',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: tfGood,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Tap any question below for an instant grounded brief with official & community citations:',
            style: TextStyle(fontSize: 13, color: tfMuted, height: 1.45),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < quickPrompts.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            InkWell(
              onTap: () => Get.toNamed('/advisor', arguments: quickPrompts[i].$4),
              borderRadius: BorderRadius.circular(9),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF9F6),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: tfHair),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: tfPaper,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: tfHair),
                      ),
                      child: Text(
                        quickPrompts[i].$1,
                        style: const TextStyle(
                          fontFamily: 'JetBrains Mono',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: tfNavy,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Directionality(
                        textDirection:
                            quickPrompts[i].$2 ? TextDirection.rtl : TextDirection.ltr,
                        child: Text(
                          quickPrompts[i].$3,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: tfInk,
                            fontWeight: FontWeight.w500,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.arrow_forward_rounded, size: 15, color: tfAccent),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TfTextAction(
              label: 'Open full AI Advisor',
              onPressed: () => Get.toNamed('/advisor'),
            ),
          ),
        ],
      ),
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Padding(
          padding: EdgeInsets.fromLTRB(pad, small ? 20 : 32, pad, small ? 18 : 26),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 7, child: left),
                    const SizedBox(width: 36),
                    Expanded(flex: 5, child: right),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    left,
                    const SizedBox(height: 20),
                    right,
                  ],
                ),
        ),
      ),
    );
  }

  // ── Live Opportunities + Start Preparing Now (7:5 Radar) ─────────────────

  Widget _liveNowSection(bool small, bool wide) {
    final now = DateTime.now();
    final upcoming = CommunityIntelligenceService.upcomingPrepPrograms(
      _calendar,
      now,
      limit: 5,
    );

    final activeList = _liveTab == 'closing'
        ? _feed.closing
        : _liveTab == 'must'
            ? _feed.mustKnow
            : _feed.allOpen;
    final previewRows = activeList.take(5).toList();

    Widget tabChip(String key, String label, int count) {
      final selected = _liveTab == key;
      return InkWell(
        onTap: () => setState(() => _liveTab = key),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? tfNavy : tfTile,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: selected ? tfNavy : tfHair),
          ),
          child: Text(
            _loading ? label : '$label ($count)',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : tfInk,
            ),
          ),
        ),
      );
    }

    final liveCard = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: tfPaper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tfHair),
        boxShadow: const [
          BoxShadow(color: Color(0x0A161A22), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Live Opportunities & Deadlines',
                        style: TextStyle(
                          fontFamily: 'Bricolage Grotesque',
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: tfInk,
                          letterSpacing: -0.35,
                        ),
                      ),
                    ),
                    TfTextAction(
                      label: 'All bulletins',
                      onPressed: () => Get.toNamed('/bulletins'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    tabChip('closing', 'Closing Soon', _feed.closing.length),
                    tabChip('open', 'All Open', _feed.allOpen.length),
                    tabChip('must', 'Must-Know', _feed.mustKnow.length),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: tfHair),
          if (_loading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: const [
                  _RowSkeleton(),
                  _RowSkeleton(),
                  _RowSkeleton(),
                  _RowSkeleton(),
                ],
              ),
            )
          else if (previewRows.isEmpty)
            const _Empty('No live opportunities in this filter right now.')
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  for (var i = 0; i < previewRows.length; i++)
                    _Row(o: previewRows[i], isLast: i == previewRows.length - 1),
                ],
              ),
            ),
          if (!_loading && activeList.length > previewRows.length) ...[
            const Divider(height: 1, thickness: 1, color: tfHair),
            InkWell(
              onTap: () => Get.toNamed(
                _liveTab == 'closing'
                    ? '/bulletins?tab=closing'
                    : _liveTab == 'must'
                        ? '/bulletins?tab=essential'
                        : '/bulletins',
              ),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  children: [
                    Text(
                      'Showing ${previewRows.length} of ${activeList.length} live opportunities',
                      style: const TextStyle(fontSize: 12.5, color: tfMuted),
                    ),
                    const Spacer(),
                    const Text(
                      'See full list →',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: tfNavy,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );

    final prepCard = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: tfPaper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tfHair),
        boxShadow: const [
          BoxShadow(color: Color(0x0A161A22), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Start Preparing Now',
                        style: TextStyle(
                          fontFamily: 'Bricolage Grotesque',
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: tfInk,
                          letterSpacing: -0.35,
                        ),
                      ),
                    ),
                    TfTextAction(
                      label: '40-program calendar',
                      onPressed: () => Get.toNamed('/calendar'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Programs whose preparation triggers this season — tap to generate your prep checklist.',
                  style: TextStyle(fontSize: 12.5, color: tfMuted, height: 1.45),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: tfHair),
          if (upcoming.isEmpty)
            const _Empty('Loading 40-program seasonal calendar...')
          else
            for (var i = 0; i < upcoming.length; i++) ...[
              if (i > 0) const Divider(height: 1, thickness: 0.7, color: tfHair),
              _PrepTriggerRow(program: upcoming[i], now: now),
            ],
        ],
      ),
    );

    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 7, child: liveCard),
          const SizedBox(width: 20),
          Expanded(flex: 5, child: prepCard),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        liveCard,
        const SizedBox(height: 16),
        prepCard,
      ],
    );
  }

  // ── Clean Structured Directory Index ──────────────────────────────────────

  Widget _directoryIndexSection(bool small, bool wide) {
    final items = [
      (
        '01',
        'University Admissions & Peer Reality',
        'Compare 1,500+ international admission routes, 26 scholarship hubs, and verified Egyptian student insights.',
        '/study',
        [('Admissions Hub', '/study'), ('1,500+ Universities', '/study/universities'), ('Programs', '/study/programs')],
      ),
      (
        '02',
        'Live Bulletins & Track Directories',
        'Switch between All Open, Closing Soon, and Must-Know scholarships or browse activities, internships, and research.',
        '/bulletins',
        [('Live Bulletins', '/bulletins'), ('4 Directories', '/directories')],
      ),
      (
        '03',
        '12-Month Predictive Prep Calendar',
        '40 recurring scholarships mapped by when preparation starts vs when official application windows peak.',
        '/calendar',
        [('Open Prep Calendar', '/calendar')],
      ),
      (
        '04',
        'Bilingual AI Advisor (Arabic & English)',
        'Query 118,432 Telegram & WhatsApp messages and official pages for deadlines, document rules, and hidden traps.',
        '/advisor',
        [('Open AI Advisor', '/advisor')],
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Everything inside TF News',
          style: TextStyle(
            fontFamily: 'Bricolage Grotesque',
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: tfInk,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Explore admissions pathways, track deadlines, or ask the bilingual advisor directly.',
          style: TextStyle(fontSize: 13.5, color: tfMuted),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: tfPaper,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tfHair),
            boxShadow: const [
              BoxShadow(color: Color(0x0A161A22), blurRadius: 4, offset: Offset(0, 1)),
            ],
          ),
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(height: 1, thickness: 1, color: tfHair),
                InkWell(
                  onTap: () => Get.toNamed(items[i].$4),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: small ? 16 : 22,
                      vertical: 16,
                    ),
                    child: wide
                        ? Row(
                            children: [
                              SizedBox(
                                width: 36,
                                child: Text(
                                  items[i].$1,
                                  style: const TextStyle(
                                    fontFamily: 'JetBrains Mono',
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: tfGood,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      items[i].$2,
                                      style: const TextStyle(
                                        fontFamily: 'Bricolage Grotesque',
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: tfInk,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      items[i].$3,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        color: tfMuted,
                                        height: 1.45,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 20),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  for (final link in items[i].$5)
                                    OutlinedButton(
                                      onPressed: () => Get.toNamed(link.$2),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: tfNavy,
                                        side: const BorderSide(color: tfHair),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      child: Text('${link.$1} →'),
                                    ),
                                ],
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    items[i].$1,
                                    style: const TextStyle(
                                      fontFamily: 'JetBrains Mono',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: tfGood,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      items[i].$2,
                                      style: const TextStyle(
                                        fontFamily: 'Bricolage Grotesque',
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w700,
                                        color: tfInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                items[i].$3,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: tfMuted,
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  for (final link in items[i].$5)
                                    OutlinedButton(
                                      onPressed: () => Get.toNamed(link.$2),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: tfNavy,
                                        side: const BorderSide(color: tfHair),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        textStyle: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      child: Text('${link.$1} →'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ── Connected TF Unions Ecosystem Footer Strip ────────────────────────────

  Widget _ecosystemStrip(bool small, bool wide) {
    final portals = [
      (
        'Application Blind Spots',
        'Blocked portals, hidden rules & Egyptian bottlenecks',
        'https://guides.tfunions.com/blind-spots',
      ),
      (
        'Playbooks & Myth-Busting',
        '14 bilingual guides & 74 applicant myths debunked',
        'https://guides.tfunions.com',
      ),
      (
        'Egypt Report 2026',
        'Research digest from 118,432 community messages',
        'https://tfunions.com/report-2026',
      ),
      (
        'TF Unions Connect',
        'Verified Telegram communities & partner portals',
        'https://connect.tfunions.com',
      ),
    ];

    Widget portalCard((String, String, String) p) {
      return InkWell(
        onTap: () => CommunityIntelligenceService.openUrl(p.$3),
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tfPaper,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: tfHair),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      p.$1,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: tfNavy,
                      ),
                    ),
                  ),
                  const Icon(Icons.open_in_new_rounded, size: 14, color: tfMuted),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                p.$2,
                style: const TextStyle(
                  fontSize: 12,
                  color: tfMuted,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(small ? 16 : 20),
      decoration: BoxDecoration(
        color: const Color(0xFFFAF9F6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tfHair),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Connected TF Unions Portals',
            style: TextStyle(
              fontFamily: 'Bricolage Grotesque',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: tfInk,
            ),
          ),
          const SizedBox(height: 12),
          if (wide)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < portals.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(child: portalCard(portals[i])),
                  ],
                ],
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < portals.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  portalCard(portals[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }

  // ── Unified Search Results Ledger ─────────────────────────────────────────

  Widget _searchResultsPanel(
    List<Opportunity> matches,
    List<CalendarProgram> calMatches,
    List<University> uniMatches,
  ) {
    final total = matches.length + calMatches.length + uniMatches.length;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: tfPaper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tfHair),
        boxShadow: const [
          BoxShadow(color: Color(0x0A161A22), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 14),
            child: Row(
              children: [
                Text(
                  'Search results ($total)',
                  style: const TextStyle(
                    fontFamily: 'Bricolage Grotesque',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: tfInk,
                  ),
                ),
                const Spacer(),
                TfTextAction(
                  label: 'Clear filter',
                  icon: Icons.close_rounded,
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _query = '');
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: tfHair),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
            child: InkWell(
              onTap: () => Get.toNamed('/advisor', arguments: _query.trim()),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: tfTealSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: tfTealBorder),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.auto_awesome_outlined, size: 17, color: tfGood),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Ask the Bilingual AI Advisor about "${_query.trim()}"',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: tfGood,
                        ),
                      ),
                    ),
                    const Icon(Icons.arrow_forward_rounded, size: 16, color: tfGood),
                  ],
                ),
              ),
            ),
          ),
          if (total == 0 && !_unisLoading)
            const _Empty('No matching listings yet — tap above to query all 118,432 community posts.')
          else ...[
            if (matches.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(22, 8, 22, 4),
                child: Text(
                  'Live Opportunities & Directories',
                  style: TextStyle(
                    fontFamily: 'JetBrains Mono',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: tfMuted,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Column(
                  children: [
                    for (var i = 0; i < matches.length; i++)
                      _Row(o: matches[i], isLast: i == matches.length - 1),
                  ],
                ),
              ),
            ],
            if (calMatches.isNotEmpty) ...[
              const Divider(height: 1, thickness: 1, color: tfHair),
              const Padding(
                padding: EdgeInsets.fromLTRB(22, 12, 22, 4),
                child: Text(
                  'Predictive Prep Calendar',
                  style: TextStyle(
                    fontFamily: 'JetBrains Mono',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: tfMuted,
                  ),
                ),
              ),
              for (final p in calMatches.take(6))
                _PrepTriggerRow(program: p, now: DateTime.now()),
            ],
            if (uniMatches.isNotEmpty) ...[
              const Divider(height: 1, thickness: 1, color: tfHair),
              const Padding(
                padding: EdgeInsets.fromLTRB(22, 12, 22, 4),
                child: Text(
                  'University Admissions Routes',
                  style: TextStyle(
                    fontFamily: 'JetBrains Mono',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: tfMuted,
                  ),
                ),
              ),
              for (final u in uniMatches)
                InkWell(
                  onTap: () => Get.toNamed('/admissions/university/${u.uniId}'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${u.name} · ${u.country}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: tfInk,
                            ),
                          ),
                        ),
                        if (u.waysFound > 0)
                          Text(
                            '${u.waysFound} pathways',
                            style: const TextStyle(fontSize: 12.5, color: tfGood, fontWeight: FontWeight.w600),
                          ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 15, color: tfMuted),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _PrepTriggerRow extends StatelessWidget {
  final CalendarProgram program;
  final DateTime now;
  const _PrepTriggerRow({required this.program, required this.now});

  @override
  Widget build(BuildContext context) {
    final prepNow = CommunityIntelligenceService.isPrepareNow(program, now);
    final triggerText = program.prepTriggerMonth.isNotEmpty
        ? 'Prep: ${program.prepTriggerMonth}'
        : 'Year-round';
    final peakText = program.peakMonths.isNotEmpty
        ? 'Peak: ${program.peakMonths.take(3).join('–')}'
        : '';

    return InkWell(
      onTap: () => Get.toNamed(
        '/advisor',
        arguments:
            'How should an Egyptian student prepare now for ${program.name} (timeline, requirements, documents, and selection tips)?',
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    program.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: tfInk,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    peakText.isNotEmpty
                        ? '${program.category} · $peakText'
                        : program.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: tfMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: prepNow ? tfTealSoft : tfTile,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: prepNow ? tfTealBorder : tfHair),
              ),
              child: Text(
                triggerText,
                style: TextStyle(
                  fontFamily: 'JetBrains Mono',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: prepNow ? tfGood : tfMuted,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.arrow_forward_rounded, size: 15, color: tfMuted),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final VoidCallback onRetry;
  const _ErrorBanner({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tfTile,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tfHair),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Live feed could not refresh. Showing cached results if available.',
              style: TextStyle(fontSize: 13.5, color: tfInk),
            ),
          ),
          const SizedBox(width: 12),
          TfTextAction(label: 'Retry', onPressed: onRetry),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dedicated Page: Opportunity Directories (/directories)
// ---------------------------------------------------------------------------

class DirectoriesPage extends StatefulWidget {
  const DirectoriesPage({super.key});

  @override
  State<DirectoriesPage> createState() => _DirectoriesPageState();
}

class _DirectoriesPageState extends State<DirectoriesPage> {
  _Feed _feed = const _Feed();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadFeed().then((feed) {
      if (!mounted) return;
      setState(() {
        _feed = feed;
        _loading = false;
      });
    }).catchError((_) {
      if (!mounted) return;
      setState(() => _loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return TfPage(
      backLabel: 'Home',
      slivers: (context, l) => [
        l.gap(16),
        l.box(
          TfTitle(
            title: 'Opportunity directories',
            subtitle: 'Browse admissions guides, extracurricular activities, internships, and research programs.',
            small: l.small,
          ),
        ),
        l.gap(20),
        l.box(_admissionsShowcase(l.small, l.wide)),
        l.gap(20),
        l.box(_divisionRow(l.small, l.wide)),
      ],
    );
  }

  Widget _admissionsShowcase(bool small, bool wide) {
    final s = OpportunitySection.study;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: tfPaper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tfHair),
        boxShadow: const [
          BoxShadow(color: Color(0x0A161A22), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: const BoxDecoration(
                color: tfGood,
                borderRadius: BorderRadius.horizontal(left: Radius.circular(12)),
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.all(small ? 20 : 28),
                child: wide
                    ? Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Text(
                                      '01 · Featured division',
                                      style: TextStyle(
                                        fontFamily: 'JetBrains Mono',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: tfGood,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: tfTile,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        '1,500+ verified routes',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: tfInk,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  s.title,
                                  style: const TextStyle(
                                    fontFamily: 'Bricolage Grotesque',
                                    fontSize: 25,
                                    fontWeight: FontWeight.w700,
                                    color: tfInk,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  s.subtitle,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    color: tfMuted,
                                    height: 1.55,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 24),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              TfTextAction(
                                label: 'Universities',
                                icon: Icons.account_balance_outlined,
                                onPressed: () => Get.toNamed('/study/universities'),
                              ),
                              TfTextAction(
                                label: 'Programs',
                                icon: Icons.menu_book_outlined,
                                onPressed: () => Get.toNamed('/study/programs'),
                              ),
                              TfPrimaryButton(
                                label: 'Open guide',
                                icon: Icons.arrow_forward_rounded,
                                onPressed: () => Get.toNamed(s.route),
                              ),
                            ],
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '01 · Verified admissions (1,500+ routes)',
                            style: TextStyle(
                              fontFamily: 'JetBrains Mono',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: tfGood,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            s.title,
                            style: const TextStyle(
                              fontFamily: 'Bricolage Grotesque',
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: tfInk,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            s.subtitle,
                            style: const TextStyle(fontSize: 14, color: tfMuted, height: 1.5),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              TfPrimaryButton(
                                label: 'Open guide',
                                icon: Icons.arrow_forward_rounded,
                                onPressed: () => Get.toNamed(s.route),
                              ),
                              TfTextAction(
                                label: 'Universities',
                                onPressed: () => Get.toNamed('/study/universities'),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _divisionRow(bool small, bool wide) {
    final others = [
      OpportunitySection.activities,
      OpportunitySection.internships,
      OpportunitySection.programs,
    ];
    if (wide) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < others.length; i++) ...[
              if (i > 0) const SizedBox(width: 16),
              Expanded(
                child: _DivisionCard(
                  index: '0${i + 2}',
                  section: others[i],
                  openCount: _feed.bySection[others[i].id],
                  loading: _loading,
                ),
              ),
            ],
          ],
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < others.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _DivisionCard(
            index: '0${i + 2}',
            section: others[i],
            openCount: _feed.bySection[others[i].id],
            loading: _loading,
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Dedicated Page: Live Bulletins & Deadlines (/bulletins)
// ---------------------------------------------------------------------------

class BulletinsPage extends StatefulWidget {
  const BulletinsPage({super.key});

  @override
  State<BulletinsPage> createState() => _BulletinsPageState();
}

class _BulletinsPageState extends State<BulletinsPage> {
  Future<_Feed>? _future;
  _Feed _feed = const _Feed();
  bool _loading = true;
  Object? _error;
  String _bulletinTab = 'All Open';

  @override
  void initState() {
    super.initState();
    final tabParam = Get.parameters['tab'];
    if (tabParam == 'closing') {
      _bulletinTab = 'Closing Soon';
    } else if (tabParam == 'essential') {
      _bulletinTab = 'Must-Know';
    }
    _retry();
  }

  void _retry() {
    setState(() {
      _loading = true;
      _error = null;
    });
    final f = _loadFeed();
    _future = f;
    f.then((feed) {
      if (!mounted || _future != f) return;
      setState(() {
        _feed = feed;
        _loading = false;
      });
    }).catchError((Object e) {
      if (!mounted || _future != f) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    });
  }

  List<Opportunity> _activeBulletins() {
    switch (_bulletinTab) {
      case 'Closing Soon':
        return _feed.closing;
      case 'Must-Know':
        return _feed.mustKnow;
      default:
        return _feed.allOpen;
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _activeBulletins();
    return TfPage(
      backLabel: 'Home',
      slivers: (context, l) => [
        l.gap(16),
        l.box(
          TfTitle(
            title: 'Live bulletins & deadlines',
            subtitle: 'Click any entry for requirements, benefits, and verified application links.',
            small: l.small,
          ),
        ),
        l.gap(20),
        l.box(
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: tfPaper,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: tfHair),
              boxShadow: const [
                BoxShadow(color: Color(0x0A161A22), blurRadius: 4, offset: Offset(0, 1)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    l.small ? 18 : 24,
                    l.small ? 16 : 20,
                    l.small ? 18 : 24,
                    16,
                  ),
                  child: Wrap(
                    spacing: 14,
                    runSpacing: 12,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TfSegmented(
                        items: const ['All Open', 'Closing Soon', 'Must-Know'],
                        selected: _bulletinTab,
                        onSelected: (v) => setState(() => _bulletinTab = v),
                      ),
                      TfTextAction(
                        label: 'Refresh',
                        icon: Icons.refresh_rounded,
                        onPressed: _retry,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, thickness: 1, color: tfHair),
                if (_error != null && !_loading)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: tfTile,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: tfHair),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Live deadlines could not load. Check your connection.',
                              style: TextStyle(fontSize: 13.5, color: tfInk),
                            ),
                          ),
                          const SizedBox(width: 12),
                          TfTextAction(label: 'Retry', onPressed: _retry),
                        ],
                      ),
                    ),
                  )
                else if (_loading)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: l.small ? 18 : 24),
                    child: Column(
                      children: [for (var i = 0; i < 4; i++) const _RowSkeleton()],
                    ),
                  )
                else if (rows.isEmpty)
                  const _Empty('No active entries match this filter right now.')
                else
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: l.small ? 18 : 24),
                    child: Column(
                      children: [
                        for (var i = 0; i < rows.length; i++)
                          _Row(o: rows[i], isLast: i == rows.length - 1),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Division Card (Extracurriculars, Internships, Programs)
// ---------------------------------------------------------------------------

class _DivisionCard extends StatefulWidget {
  final String index;
  final OpportunitySection section;
  final int? openCount;
  final bool loading;

  const _DivisionCard({
    required this.index,
    required this.section,
    required this.openCount,
    required this.loading,
  });

  @override
  State<_DivisionCard> createState() => _DivisionCardState();
}

class _DivisionCardState extends State<_DivisionCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.section;
    final statText = widget.loading
        ? 'Loading...'
        : '${widget.openCount ?? 0} open now';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: () => Get.toNamed(s.route),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: tfPaper,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _hover ? tfAccent : tfHair,
              width: _hover ? 1.5 : 1,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A161A22),
                blurRadius: 4,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: tfTile,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      widget.index,
                      style: const TextStyle(
                        fontFamily: 'JetBrains Mono',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: tfInk,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (widget.loading)
                    const Pulse(child: SkeletonBox(width: 64, height: 12))
                  else
                    Text(
                      statText,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: tfGood,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                s.title,
                style: const TextStyle(
                  fontFamily: 'Bricolage Grotesque',
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: tfInk,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                s.subtitle,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: tfMuted,
                  height: 1.5,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 14),
              Row(
                children: const [
                  Text(
                    'Browse listings',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: tfAccent,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded, size: 15, color: tfAccent),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bulletin Row
// ---------------------------------------------------------------------------

class _Row extends StatefulWidget {
  final Opportunity o;
  final bool isLast;
  const _Row({required this.o, this.isLast = false});

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final o = widget.o;
    final label = o.dateLabel(DateTime.now());
    final urgent = label.tone == DateTone.urgent;
    final dateColor = label.color(tfMuted);
    final rawSection = o.section.trim();
    final sectionLabel = rawSection.isEmpty
        ? 'Opportunity'
        : '${rawSection[0].toUpperCase()}${rawSection.substring(1)}';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: InkWell(
        onTap: () => Get.toNamed('/opportunity/${o.id}'),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: _hover ? const Color(0xFFFAF9F6) : Colors.transparent,
            border: Border(
              bottom: widget.isLast
                  ? BorderSide.none
                  : const BorderSide(color: tfHair, width: 0.8),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: tfTile,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            sectionLabel,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: tfInk,
                            ),
                          ),
                        ),
                        if (o.category.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            o.category,
                            style: const TextStyle(
                              fontSize: 12,
                              color: tfMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      o.title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: _hover ? tfAccent : tfInk,
                      ),
                    ),
                    if (o.shortDescription.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        o.shortDescription,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13.5, color: tfMuted),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    label.text,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: dateColor,
                      fontWeight: urgent ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: tfMuted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: tfHair, width: 0.7)),
      ),
      child: const Pulse(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(width: 90, height: 11),
            SizedBox(height: 8),
            SkeletonBox(width: 260, height: 15),
            SizedBox(height: 6),
            SkeletonBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      child: Center(
        child: Text(
          text,
          style: const TextStyle(fontSize: 14, color: tfMuted),
        ),
      ),
    );
  }
}
