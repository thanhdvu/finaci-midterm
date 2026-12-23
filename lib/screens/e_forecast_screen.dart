// 화면 ④ — 목표일 전망 상세 (Provider · FutureBuilder 2개: 서버 자료 / 외부 환율 API)
// ┌──────── 디자인 가이드 대응표: ④ 목표일 전망 상세 (기말 신규) ─────────────────────┐
// │ F-1 AppBar + 목표일 버튼(showDatePicker)       목표일 선택              P03·P07 │
// │ F-2 Card + AnimatedSwitcher                    현재 → 예상 요약(계산)    P01     │
// │ F-3 Card + PaymentLineTile                     반영 항목 · KRW 환산      P06·P07 │
// │ F-4 Card + PaymentLineTile                     제외 항목과 이유          P01·P05 │
// │ F-5 SegmentedButton + FutureBuilder            참고 환율(외부 API)       P01·P09 │
// │ F-6 Card + Text                                계산 규칙 안내            P10     │
// │ F-7 FilledButton → ⑤                           급여 지연 비교            P07     │
// └──────────────────────────────────────────────────────────────────────────────┘
// 환율 API가 실패해도 원래 금액과 고정 예시 환율로 계산한 전망은 그대로 둔다(환산값만 숨김).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../forecast.dart';
import '../models.dart';
import '../planner_store.dart';
import '../routes.dart';
import '../widgets.dart';
import 'b_detail_screen.dart';

const referenceBases = ['KRW', 'VND', 'USD'];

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
                subtitle: '원래 통화 금액 옆에 고정 예시 환율 KRW 환산을 함께 보여 줘요.',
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
              final rates = _ReferenceRateCard(
                forecast: forecast,
                balances: store.outlook?.balances ?? const [],
              ); // F-5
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
                                      rates,
                                      const SizedBox(height: 12),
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
                            rates,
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
                  row('현재 잔액(실제)', formatMoney('KRW', forecast.currentKrw)),
                  row(
                    '반영 수입',
                    formatSignedKrw(forecast.incomeKrw),
                    color: finaciPositive,
                  ),
                  row(
                    '반영 지출',
                    formatSignedKrw(forecast.expenseKrw),
                    color: finaciAccentText,
                  ),
                  const Divider(),
                  Semantics(
                    label:
                        '목표일 예상 잔액 ${formatMoney('KRW', forecast.projectedKrw)}, 예상값이며 보장 잔액이 아닙니다',
                    excludeSemantics: true,
                    child: row(
                      '목표일 예상 잔액',
                      formatMoney('KRW', forecast.projectedKrw),
                      strong: true,
                    ),
                  ),
                ],
              ),
            ), // F-2 P01
            const SizedBox(height: 4),
            Text(
              '예상값이며 보장 잔액이 아닙니다. 현재와 예상의 차이는 아래 반영 항목의 합계예요.',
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

class _ReferenceRateCard extends StatelessWidget {
  const _ReferenceRateCard({required this.forecast, required this.balances});
  final Forecast forecast;
  final List<CurrencyBalance> balances;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PlannerStore>();
    final text = Theme.of(context).textTheme;
    final currencies = {
      for (final b in balances) b.currency,
      for (final l in forecast.included) l.payment.currency,
    }..remove(store.rateBase);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('참고 환율 · 실시간 공개 API', style: text.titleMedium),
            const SizedBox(height: 4),
            Text(
              '전망 계산은 고정 예시 환율을 써요. 여기서는 오늘 환율로 바꾸면 얼마인지 참고로만 보여 줍니다.',
              style: text.bodySmall?.copyWith(color: finaciMuted),
            ),
            const SizedBox(height: 10),
            SegmentedButton<String>(
              segments: [
                for (final b in referenceBases)
                  ButtonSegment(value: b, label: Text(b)),
              ],
              selected: {store.rateBase},
              onSelectionChanged: (v) => store.setRateBase(v.first),
            ),
            const SizedBox(height: 12),
            FutureBuilder<ReferenceRates>(
              future: store.ratesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: LinearProgressIndicator(),
                  );
                }
                final rates = snapshot.data;
                if (snapshot.hasError || rates == null) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${snapshot.error ?? '참고 환율을 받지 못했습니다.'}\n원래 금액과 고정 환율 전망은 그대로 볼 수 있어요.',
                        style: text.bodySmall?.copyWith(
                          color: finaciAccentText,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: store.retryRates,
                        icon: const Icon(Icons.refresh),
                        label: const Text('환율 다시 받기'),
                      ),
                    ],
                  ); // F-5 P09
                }
                final base = rates.base;
                double? sumIn(Iterable<(String, int)> items) {
                  var total = 0.0;
                  for (final (currency, amount) in items) {
                    final v = rates.toBase(currency, amount);
                    if (v == null) return null;
                    total += v;
                  }
                  return total;
                }

                final current = sumIn(
                  balances.map((b) => (b.currency, b.amount)),
                );
                final change = sumIn(
                  forecast.included.map(
                    (l) => (
                      l.payment.currency,
                      l.payment.isIncome ? l.payment.amount : -l.payment.amount,
                    ),
                  ),
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final c in currencies)
                      if (rates.toBase(c, 1) != null)
                        Text(
                          '1 $c ≈ ${_rateText(rates.toBase(c, 1)!)} $base',
                          style: text.bodyMedium,
                        ),
                    const SizedBox(height: 8),
                    if (current != null)
                      Text(
                        '현재 잔액 참고 환산: ${formatApprox(base, current)}',
                        style: text.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (current != null && change != null)
                      Text(
                        '목표일 예상 참고 환산: ${formatApprox(base, current + change)}',
                        style: text.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      '출처: Rates By Exchange Rate API (open.er-api.com) · 갱신 ${rates.updatedAt}',
                      style: text.bodySmall?.copyWith(color: finaciMuted),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  static String _rateText(double value) {
    if (value >= 100) return value.toStringAsFixed(0);
    if (value >= 1) return value.toStringAsFixed(2);
    return value.toStringAsPrecision(3);
  }
}

class _RulesCard extends StatelessWidget {
  const _RulesCard({required this.rateLabel});
  final String rateLabel;

  @override
  Widget build(BuildContext context) => Card(
    color: finaciAccentSurface,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FinaciMascot(size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '계산 규칙: 현재 잔액에 기준일 다음 날부터 목표일까지 예정된 수입을 더하고 지출을 뺍니다. 외화는 $rateLabel 같은 고정 예시 환율로 환산해요. 변동 지출, 환율 변화, 환전 수수료와 미입력 항목은 넣지 않습니다. 금융 조언이 아닙니다.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: finaciInk),
            ),
          ),
        ],
      ),
    ),
  ); // F-6 P10
}
