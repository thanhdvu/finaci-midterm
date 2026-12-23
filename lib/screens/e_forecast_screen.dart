// 화면 ④ — 목표일 전망 상세 (Provider · FutureBuilder: 서버 자료)
// ┌──────── 디자인 가이드 대응표: ④ 목표일 전망 상세 (기말 신규) ─────────────────────┐
// │ F-1 AppBar + 목표일 버튼(showDatePicker)       목표일 선택              P03·P07 │
// │ F-2 Card + AnimatedSwitcher                    현재 → 예상 요약(계산)    P01     │
// │ F-3 Card + PaymentLineTile                     반영 항목 · KRW 환산      P06·P07 │
// │ F-4 Card + PaymentLineTile                     제외 항목과 이유          P01·P05 │
// │ F-6 Card + Text                                계산 규칙 안내            P10     │
// │ F-7 FilledButton → ⑤                           급여 지연 비교            P07     │
// └──────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../forecast.dart';
import '../currency_menu.dart';
import '../planner_store.dart';
import '../routes.dart';
import '../widgets.dart';
import 'b_detail_screen.dart';

class ForecastScreen extends StatefulWidget {
  const ForecastScreen({super.key, this.focusKey});

  /// ①·③에서 누른 항목(occurrenceKey). 같은 항목을 강조해 재인하게 한다.
  final String? focusKey;

  @override
  State<ForecastScreen> createState() => _ForecastScreenState();
}

class _ForecastScreenState extends State<ForecastScreen> {
  // STATE: 제외 항목 펼치기 → F-4 (화면 안 상태라 setState)
  bool _showExcluded = true;

  Future<void> _pickGoal(PlannerStore store) async {
    final base = parseIsoDate(store.assumptions.baseDate);
    final current = parseIsoDate(store.goalDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: base.add(const Duration(days: 1)),
      lastDate: DateTime(base.year + 3, 12, 31),
      helpText: '목표일 선택',
    );
    if (picked != null) {
      store.setGoalDate(isoDate(picked)); // STATE: 목표일 → ①·④·⑤
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PlannerStore>();
    return Scaffold(
      backgroundColor: finaciCanvas,
      appBar: AppBar(
        title: const Text('목표일 전망'),
        actions: [
          TextButton.icon(
            onPressed: store.hasData ? () => _pickGoal(store) : null,
            icon: const Icon(Icons.event_outlined),
            label: Text(formatShortDate(store.goalDate)),
          ), // F-1 P03 · P07
          const CurrencyMenu(),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<PlannerData>(
        future: store.loadFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LoadingView(label: '전망 근거를 불러오는 중…');
          }
          if (snapshot.hasError) {
            return ErrorView(
              title: '전망을 불러오지 못했습니다.',
              message: '${snapshot.error}',
              onRetry: store.reload,
            );
          }
          final forecast = store.forecast();
          if (forecast == null) {
            return const EmptyView(message: '전망을 만들 자료가 없습니다.');
          }
          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;
              final summary = _SummaryCard(forecast: forecast);
              final included = _LinesCard(
                title: '전망에 반영한 항목 ${forecast.included.length}건',
                subtitle: '고정 예시 환율 KRW 환산',
                lines: forecast.included,
                focusKey: widget.focusKey,
                emptyText: '목표일 전에 예정된 항목이 없어요.',
              ); // F-3 P06 · P07
              final excluded = _ExcludedCard(
                forecast: forecast,
                expanded: _showExcluded,
                focusKey: widget.focusKey,
                onToggle: () => setState(() => _showExcluded = !_showExcluded),
              ); // F-4 P01 · P05
              final rules = _RulesCard(rateLabel: store.assumptions.rateLabel);
              final delay = FilledButton.icon(
                onPressed: () => openDelayCompare(context),
                icon: const Icon(Icons.compare_arrows_rounded),
                label: const Text('예정 수입이 늦어지면? 비교하기'),
              ); // F-7 P07
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    children: wide
                        ? [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 6,
                                  child: Column(
                                    children: [
                                      summary,
                                      const SizedBox(height: 12),
                                      included,
                                      const SizedBox(height: 12),
                                      excluded,
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 18),
                                Expanded(
                                  flex: 4,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      rules,
                                      const SizedBox(height: 12),
                                      delay,
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ]
                        : [
                            summary,
                            const SizedBox(height: 12),
                            included,
                            const SizedBox(height: 12),
                            excluded,
                            const SizedBox(height: 12),
                            rules,
                            const SizedBox(height: 12),
                            delay,
                          ],
                  ),
                ),
              );
            },
          );
        },
      ),
      bottomNavigationBar: FinaciBottomNavigationBar(
        selectedIndex: 3,
        onDestinationSelected: (i) => onBottomDestination(context, i, 3),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.forecast});
  final Forecast forecast;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    Widget row(
      String label,
      String value, {
      Color? color,
      bool strong = false,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: text.bodyMedium)),
          Text(
            value,
            style: (strong ? text.titleLarge : text.bodyLarge)?.copyWith(
              color: color ?? finaciInk,
              fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('현재 → 목표일 예상', style: text.titleLarge),
            const SizedBox(height: 4),
            Text(
              '기준일 ${formatLongDate(isoDate(forecast.baseDate))} → 목표일 ${formatLongDate(isoDate(forecast.goalDate))}',
              style: text.bodySmall?.copyWith(color: finaciMuted),
            ),
            const SizedBox(height: 12),
            // 왜 움직이나: 목표일을 바꾸면 숫자만 조용히 바뀌어 변화를 놓치기 쉬워서,
            // 220ms 페이드로 '값이 새로 계산됐다'는 것만 알려 준다(정보가 아니라 변화 신호).
            // Reduce Motion(동작 줄이기)을 켠 기기에서는 Duration.zero로 바로 바꾼다.
            AnimatedSwitcher(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              child: Column(
                key: ValueKey('${forecast.goalDate}-${forecast.projectedKrw}'),
                children: [
                  row('현재 잔액(실제)', context.money('KRW', forecast.currentKrw)),
                  row(
                    '반영 수입',
                    '+${context.money('KRW', forecast.incomeKrw)}',
                    color: finaciPositive,
                  ),
                  row(
                    '반영 지출',
                    '−${context.money('KRW', forecast.expenseKrw.abs())}',
                    color: finaciAccentText,
                  ),
                  const Divider(),
                  Semantics(
                    label:
                        '목표일 예상 잔액 ${context.money('KRW', forecast.projectedKrw)}, 예상값이며 보장 잔액이 아닙니다',
                    excludeSemantics: true,
                    child: row(
                      '목표일 예상 잔액',
                      context.money('KRW', forecast.projectedKrw),
                      strong: true,
                    ),
                  ),
                ],
              ),
            ), // F-2 P01
            const SizedBox(height: 4),
            Text(
              '예상값 · 보장 잔액 아님',
              style: text.bodySmall?.copyWith(color: finaciAccentText),
            ),
          ],
        ),
      ),
    );
  }
}

class _LinesCard extends StatelessWidget {
  const _LinesCard({
    required this.title,
    required this.subtitle,
    required this.lines,
    required this.focusKey,
    required this.emptyText,
  });

  final String title;
  final String subtitle;
  final List<ForecastLine> lines;
  final String? focusKey;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final lastAdded = context.select<PlannerStore, int?>((s) => s.lastAddedId);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
            child: Text(
              subtitle,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: finaciMuted),
            ),
          ),
          if (lines.isEmpty)
            Padding(padding: const EdgeInsets.all(16), child: Text(emptyText)),
          for (final line in lines)
            PaymentLineTile(
              line: line,
              showKrw: true,
              highlighted: line.key == focusKey || line.payment.id == lastAdded,
            ),
        ],
      ),
    );
  }
}

class _ExcludedCard extends StatelessWidget {
  const _ExcludedCard({
    required this.forecast,
    required this.expanded,
    required this.focusKey,
    required this.onToggle,
  });

  final Forecast forecast;
  final bool expanded;
  final String? focusKey;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final excluded = forecast.excluded;
    final reasons = <String, int>{};
    for (final l in excluded) {
      reasons[l.reason] = (reasons[l.reason] ?? 0) + 1;
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            title: Text('전망에서 제외한 항목 ${excluded.length}건'),
            subtitle: Text(
              excluded.isEmpty
                  ? '등록한 항목이 모두 목표일 전에 있어요.'
                  : reasons.entries
                        .map((e) => '${e.key} ${e.value}건')
                        .join('\n'),
            ),
            trailing: excluded.isEmpty
                ? null
                : Icon(expanded ? Icons.expand_less : Icons.expand_more),
            onTap: excluded.isEmpty ? null : onToggle,
          ),
          if (expanded)
            for (final line in excluded)
              PaymentLineTile(line: line, highlighted: line.key == focusKey),
        ],
      ),
    );
  }
}

class _RulesCard extends StatelessWidget {
  const _RulesCard({required this.rateLabel});
  final String rateLabel;

  @override
  Widget build(BuildContext context) => Card(
    color: finaciAccentSurface,
    clipBehavior: Clip.antiAlias,
    child: ExpansionTile(
      leading: const FinaciMascot(size: 36),
      title: const Text('계산 규칙'),
      shape: const Border(),
      collapsedShape: const Border(),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      children: [
        Text(
          '현재 잔액에 기준일 다음 날부터 목표일까지 예정된 수입을 더하고 지출을 뺍니다. 외화는 $rateLabel 같은 고정 예시 환율로 환산해요. 변동 지출, 환율 변화, 환전 수수료와 미입력 항목은 넣지 않습니다. 금융 조언이 아닙니다.',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: finaciInk),
        ),
      ],
    ),
  ); // F-6 P10
}
