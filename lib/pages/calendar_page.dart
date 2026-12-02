// lib/pages/calendar_page.dart
// Predictive 12-Month Scholarship & Admissions Calendar (/calendar).
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tf_news/data/community_intelligence_service.dart';
import 'package:tf_news/utils/ui/tf_minimal.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<CalendarProgram> _programs = const [];
  bool _loading = true;
  String _query = '';
  String _category = 'All';

  @override
  void initState() {
    super.initState();
    CommunityIntelligenceService.loadCalendar().then((list) {
      if (!mounted) return;
      setState(() {
        _programs = list;
        _loading = false;
      });
    }).catchError((_) {
      if (!mounted) return;
      setState(() => _loading = false);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<String> _categories() {
    final set = <String>{};
    for (final p in _programs) {
      if (p.category.trim().isNotEmpty) set.add(p.category.trim());
    }
    final list = set.toList()..sort();
    return ['All', ...list];
  }

  List<CalendarProgram> _filtered() {
    final q = _query.trim().toLowerCase();
    return _programs.where((p) {
      if (_category != 'All' && p.category.trim() != _category) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          p.prepTriggerMonth.toLowerCase().contains(q) ||
          p.peakMonths.any((m) => m.toLowerCase().contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final filtered = _filtered();
    final prepNowList = _programs
        .where((p) => CommunityIntelligenceService.isPrepareNow(p, now))
        .toList()
      ..sort((a, b) => b.totalMentions.compareTo(a.totalMentions));
    final categories = _categories();

    return TfPage(
      backLabel: 'Home',
      slivers: (context, l) => [
        l.gap(16),
        l.box(
          TfTitle(
            title: 'Predictive Preparation Calendar',
            subtitle:
                'Track 40 recurring scholarships by two timelines: when to begin preparing (IELTS, essays, attestations) vs when official applications peak.',
            small: l.small,
          ),
        ),
        l.gap(14),
        l.box(_explainerLegend()),
        l.gap(16),
        if (!_loading && _query.trim().isEmpty && _category == 'All' && prepNowList.isNotEmpty) ...[
          l.box(_prepareNowHighlight(prepNowList, now)),
          l.gap(20),
        ],
        l.box(_filterCard(categories, filtered.length)),
        l.gap(14),
        if (_loading)
          l.box(const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ))
        else if (filtered.isEmpty)
          l.box(TfEmpty(
            title: 'No matching programs in this calendar view.',
            actionLabel: 'Reset filters',
            onAction: () {
              _searchCtrl.clear();
              setState(() {
                _query = '';
                _category = 'All';
              });
            },
          ))
        else
          l.rows(
            filtered.length,
            (_, i) => _CalendarRow(
              program: filtered[i],
              now: now,
              prepNow: CommunityIntelligenceService.isPrepareNow(filtered[i], now),
            ),
          ),
        l.gap(32),
      ],
    );
  }

  Widget _explainerLegend() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tfPaper,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tfHair),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: tfTealSoft,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: tfTealBorder),
                ),
                child: const Text(
                  'Start Prep',
                  style: TextStyle(
                    fontFamily: 'JetBrains Mono',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: tfGood,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Month to start English tests, essays & paperwork',
                style: TextStyle(fontSize: 12.5, color: tfMuted),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: tfTile,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: tfHair),
                ),
                child: const Text(
                  'Peak Months',
                  style: TextStyle(
                    fontFamily: 'JetBrains Mono',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: tfInk,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'When official portals & student calls open',
                style: TextStyle(fontSize: 12.5, color: tfMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _prepareNowHighlight(List<CalendarProgram> prepNowList, DateTime now) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tfTealSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tfTealBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Prepare Right Now (This & Next Month)',
            style: TextStyle(
              fontFamily: 'Bricolage Grotesque',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: tfGood,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'These recurring scholarships enter their early preparation window right now based on multi-year Egyptian applicant activity.',
            style: TextStyle(fontSize: 13, color: tfInk, height: 1.45),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final p in prepNowList.take(6))
                InkWell(
                  onTap: () => Get.toNamed(
                    '/advisor',
                    arguments:
                        'Build an early action checklist for an Egyptian student preparing now for ${p.name} (start prep: ${p.prepTriggerMonth}, peak months: ${p.peakMonths.join(", ")}).',
                  ),
                  borderRadius: BorderRadius.circular(9),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: tfPaper,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: tfTealBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: tfInk,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Start Prep: ${p.prepTriggerMonth} · Peak: ${p.peakMonths.join(", ")}',
                          style: const TextStyle(
                            fontFamily: 'JetBrains Mono',
                            fontSize: 11,
                            color: tfGood,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterCard(List<String> categories, int shownCount) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tfPaper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tfHair),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TfSearch(
            controller: _searchCtrl,
            hint: 'Filter by program name, category, or month (e.g. Jan, Germany, STEM)...',
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final cat in categories)
                InkWell(
                  onTap: () => setState(() => _category = cat),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _category == cat ? tfNavy : tfTile,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _category == cat ? tfNavy : tfHair,
                      ),
                    ),
                    child: Text(
                      cat,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _category == cat ? Colors.white : tfInk,
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              Text(
                'Showing $shownCount of ${_programs.length} programs',
                style: const TextStyle(
                  fontFamily: 'JetBrains Mono',
                  fontSize: 11.5,
                  color: tfMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CalendarRow extends StatelessWidget {
  final CalendarProgram program;
  final DateTime now;
  final bool prepNow;
  const _CalendarRow({
    required this.program,
    required this.now,
    required this.prepNow,
  });

  @override
  Widget build(BuildContext context) {
    final peakText = program.peakMonths.isEmpty
        ? 'Check official portal'
        : program.peakMonths.join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tfPaper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: prepNow ? tfTealBorder : tfHair),
        boxShadow: const [
          BoxShadow(color: Color(0x0A161A22), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                program.name,
                style: const TextStyle(
                  fontFamily: 'Bricolage Grotesque',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: tfInk,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: tfTile,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: tfHair),
                ),
                child: Text(
                  program.category,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: tfInk,
                  ),
                ),
              ),
              if (program.prepTriggerMonth.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: prepNow ? tfTealSoft : const Color(0xFFFAF9F6),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: prepNow ? tfTealBorder : tfHair),
                  ),
                  child: Text(
                    prepNow
                        ? 'Start Prep Now (${program.prepTriggerMonth})'
                        : 'Start Prep: ${program.prepTriggerMonth}',
                    style: TextStyle(
                      fontFamily: 'JetBrains Mono',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: prepNow ? tfGood : tfNavy,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Peak Months: $peakText  ·  ${program.totalMentions} Egyptian community discussions across ${program.activeYears} years',
            style: const TextStyle(fontSize: 13.5, color: tfMuted),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                onPressed: () => Get.toNamed(
                  '/advisor',
                  arguments:
                      'Build a preparation checklist for an Egyptian student applying to ${program.name} (Start Prep: ${program.prepTriggerMonth}, Peak: $peakText). Include language tests, document requirements, and common pitfalls.',
                ),
                icon: const Icon(Icons.auto_awesome_outlined, size: 15, color: tfNavy),
                label: const Text(
                  'Ask how to prepare →',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tfNavy,
                  ),
                ),
              ),
              for (final u in _displayUrls(program.topUrls))
                InkWell(
                  onTap: () => CommunityIntelligenceService.openUrl(u),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: tfTile,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: tfHair),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _hostLabel(u),
                          style: const TextStyle(
                            fontFamily: 'JetBrains Mono',
                            fontSize: 11.5,
                            color: tfNavy,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.open_in_new_rounded, size: 12, color: tfMuted),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static List<String> _displayUrls(List<String> urls) {
    const blockedHosts = [
      't.me',
      'whatsapp.com',
      'chat.whatsapp.com',
      'linktr.ee',
      'facebook.com',
      'fb.me',
      'instagram.com',
      'youtube.com',
      'youtu.be',
      'bit.ly',
      'goo.gl',
      'forms.gle',
      'docs.google.com',
    ];
    final out = <String>[];
    for (final u in urls) {
      final host = (Uri.tryParse(u)?.host ?? '').toLowerCase();
      if (host.isEmpty) continue;
      final noisy = blockedHosts.any((b) => host == b || host.endsWith('.$b'));
      if (noisy) continue;
      out.add(u);
      if (out.length >= 2) break;
    }
    return out;
  }

  static String _hostLabel(String rawUrl) {
    final host = (Uri.tryParse(rawUrl)?.host ?? rawUrl).trim();
    return host.startsWith('www.') ? host.substring(4) : host;
  }
}
