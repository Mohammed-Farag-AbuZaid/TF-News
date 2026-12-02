// lib/pages/calendar_page.dart
// Predictive Opportunity Calendar (/calendar) mined across 6 years of Egyptian student discussions.
import 'package:flutter/material.dart';
import 'package:tf_news/data/community_intelligence_service.dart';
import 'package:tf_news/utils/ui/tf_minimal.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  static const String _all = 'All Categories';
  late Future<List<CalendarProgram>> _future;
  String _selectedCat = _all;

  @override
  void initState() {
    super.initState();
    _future = CommunityIntelligenceService.loadCalendar();
  }

  @override
  Widget build(BuildContext context) {
    return TfPage(
      backLabel: 'Home',
      slivers: (_, l) => [
        l.gap(l.small ? 24 : 40),
        l.box(
          TfTitle(
            title: 'Predictive Opportunity Calendar',
            subtitle:
                'When Egypt scholarship, Olympiad, and research cohorts historically peak — showing the ideal month to start preparing 2–3 months ahead.',
            small: l.small,
          ),
        ),
        l.gap(20),
        FutureBuilder<List<CalendarProgram>>(
          future: _future,
          builder: (_, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return l.box(const TfRowSkeletons(count: 6));
            }
            if (snap.hasError) {
              return l.box(
                TfEmpty(
                  title: 'Could not load calendar',
                  actionLabel: 'Retry',
                  onAction: () => setState(() {
                    _future = CommunityIntelligenceService.loadCalendar();
                  }),
                ),
              );
            }
            final items = snap.data ?? const <CalendarProgram>[];
            final cats = <String>{
              for (final it in items) it.category,
            }.toList()
              ..sort();
            final shown = items.where((it) {
              return _selectedCat == _all || it.category == _selectedCat;
            }).toList();

            return SliverMainAxisGroup(
              slivers: [
                if (cats.isNotEmpty) ...[
                  l.box(
                    TfTabs(
                      items: [_all, ...cats],
                      selected: _selectedCat,
                      onSelected: (v) => setState(() => _selectedCat = v),
                    ),
                  ),
                  l.gap(10),
                ],
                l.box(
                  const Divider(height: 1, thickness: 0.5, color: tfHair),
                ),
                l.rows(shown.length, (_, i) {
                  final p = shown[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (p.prepTriggerMonth.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                decoration: BoxDecoration(
                                  color: tfTealSoft,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: tfTealBorder),
                                ),
                                child: Text(
                                  'Start Prep: ${p.prepTriggerMonth}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: tfGood,
                                  ),
                                ),
                              ),
                            if (p.peakMonths.isNotEmpty)
                              Text(
                                'Peak: ${p.peakMonths.join(', ')}',
                                style: const TextStyle(fontSize: 12, color: tfMuted),
                              ),
                            Text(
                              '${p.totalMentions} mentions · ${p.activeYears}y',
                              style: const TextStyle(fontSize: 12, color: tfMuted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          p.name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: tfInk,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          p.category,
                          style: const TextStyle(fontSize: 13, color: tfMuted),
                        ),
                        if (p.topUrls.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          InkWell(
                            onTap: () => CommunityIntelligenceService.openUrl(p.topUrls.first),
                            child: Text(
                              p.topUrls.first,
                              style: const TextStyle(
                                fontSize: 12,
                                color: tfNavy,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              ],
            );
          },
        ),
      ],
    );
  }
}
