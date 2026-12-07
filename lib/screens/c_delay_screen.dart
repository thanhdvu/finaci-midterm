// 화면 ⑤ — 급여 지연 비교 (중간 C의 미리 쓴 예시를 실제 계산으로 바꿈)
// ┌──────── 디자인 가이드 대응표: ⑤ 급여 지연 비교 ──────────────────────────────────┐
// │ C-1 AppBar + BackButton                      비교 닫기                P03     │
// │ C-2 DropdownButtonFormField + SegmentedButton 어떤 수입이 며칠 늦어지나  P02·P07 │
// │ C-3 LayoutBuilder + Card                     예정대로 / 지연 시 결과    P01     │
// │ C-4 Card + Text                              바뀐 근거(반영→제외)       P01·P06 │
// │ C-5 Card + FinaciMascot + Text               가정과 한계 · 조언 아님    P05·P10 │
// └──────────────────────────────────────────────────────────────────────────────┘
// 두 결과 모두 computeForecast()로 같은 규칙에 따라 계산한다. 서버나 AI에 묻지 않는다.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../forecast.dart';
import '../planner_store.dart';
import '../widgets.dart';

const delayOptions = [3, 7, 14];

class DelayScreen extends StatefulWidget {
  const DelayScreen({super.key});

  @override
  State<DelayScreen> createState() => _DelayScreenState();
}

class _DelayScreenState extends State<DelayScreen> {
  // STATE: 고른 수입·지연 일수 → C-3, C-4 (이 화면에서만 쓰는 선택이라 setState)
  String? _selectedKey;
  int _days = 7;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PlannerStore>();
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: finaciCanvas,
      appBar: AppBar(title: const Text('급여 지연 비교')), // C-1 P03
      body: FutureBuilder<PlannerData>(
        future: store.loadFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LoadingView();
          }
          if (snapshot.hasError) {
            return ErrorView(
              title: '비교할 자료를 불러오지 못했습니다.',
              message: '${snapshot.error}',
              onRetry: store.reload,
            );
          }
          final normal = store.forecast();
          final incomes =
              normal?.included.where((l) => l.payment.isIncome).toList() ??
              const <ForecastLine>[];
          if (normal == null || incomes.isEmpty) {
            return const EmptyView(
              message: '목표일 전에 예정된 수입이 없어 비교할 수 없어요.\n② 등록에서 수입을 추가해 보세요.',
            );
          }
          final selected = incomes.firstWhere(
            (l) => l.key == _selectedKey,
            orElse: () => incomes.last, // 기본: 목표일에 가장 가까운 수입
          );
          final delayed = store.forecast(delays: {selected.key: _days});
          final movedLine = delayed!.lines.firstWhere(
            (l) => l.key == selected.key,
          );
          final goal = store.outlook?.goal;
          final diff = delayed.projectedKrw - normal.projectedKrw;

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: LayoutBuilder(
                builder: (context, constraints) => ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    Text('예정 수입이 늦어지면?', style: text.headlineSmall),
                    const SizedBox(height: 4),
                    Text(
                      '목표일 ${formatLongDate(store.goalDate)} 기준으로 두 전망을 같은 규칙으로 계산해 비교해요.',
                      style: text.bodyMedium?.copyWith(color: finaciMuted),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: selected.key,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: '늦어질 수 있는 수입',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final l in incomes)
                          DropdownMenuItem(
                            value: l.key,
                            child: Text(
                              '${formatShortDate(isoDate(l.date))} · ${l.payment.name} · ${formatMoney(l.payment.currency, l.payment.amount)}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _selectedKey = v),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<int>(
                      segments: [
                        for (final d in delayOptions)
                          ButtonSegment(value: d, label: Text('$d일 지연')),
                      ],
                      selected: {_days},
                      onSelectionChanged: (v) =>
                          setState(() => _days = v.first),
                    ), // C-2 P02 · P07
                    const SizedBox(height: 16),
                    _ResultRow(
                      wide: constraints.maxWidth >= 560,
                      normalKrw: normal.projectedKrw,
                      delayedKrw: delayed.projectedKrw,
                      targetKrw: goal != null && goal.currency == 'KRW'
                          ? goal.targetAmount
                          : null,
                    ), // C-3 P01
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '바뀐 근거',
                              style: text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${selected.payment.name} ${formatMoney(selected.payment.currency, selected.payment.amount)}: '
                              '${formatShortDate(isoDate(selected.date))} → ${formatShortDate(isoDate(movedLine.date))}',
                            ),
                            const SizedBox(height: 4),
                            Text(
                              movedLine.included
                                  ? '늦어져도 목표일 전에 들어와 전망은 같아요. 다만 그 사이 지출이 먼저 나가면 중간 잔액은 줄 수 있어요.'
                                  : '목표일 뒤로 밀려 전망에서 제외돼요. 목표일 예상 잔액이 ${formatMoney('KRW', -diff)} 줄어듭니다.',
                              style: text.bodyMedium?.copyWith(
                                color: movedLine.included
                                    ? finaciInk
                                    : finaciAccentText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ), // C-4 P01 · P06
                    const SizedBox(height: 8),
                    const Card(
                      color: finaciSage,
                      child: Padding(
                        padding: EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FinaciMascot(size: 56),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '등록한 예정 항목과 고정 예시 환율로 계산한 비교예요. 변동 지출·환율 변화·수수료는 넣지 않았고, 실제 AI 호출이나 금융 조언이 아닙니다.',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ), // C-5 P05 · P10
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.wide,
    required this.normalKrw,
    required this.delayedKrw,
    required this.targetKrw,
  });

  final bool wide;
  final int normalKrw;
  final int delayedKrw;
  final int? targetKrw;

  @override
  Widget build(BuildContext context) {
    final a = _ResultCard(
      title: '예정대로 입금',
      krw: normalKrw,
      targetKrw: targetKrw,
      delayed: false,
    );
    final b = _ResultCard(
      title: '지연 시',
      krw: delayedKrw,
      targetKrw: targetKrw,
      delayed: true,
    );
    return wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: a),
              const SizedBox(width: 12),
              Expanded(child: b),
            ],
          )
        : Column(children: [a, const SizedBox(height: 10), b]);
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.title,
    required this.krw,
    required this.targetKrw,
    required this.delayed,
  });

  final String title;
  final int krw;
  final int? targetKrw;
  final bool delayed;

  @override
  Widget build(BuildContext context) {
    final color = delayed ? finaciAccentText : finaciPositive;
    final target = targetKrw;
    final gap = target == null ? null : krw - target;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  delayed
                      ? Icons.schedule_rounded
                      : Icons.check_circle_outline_rounded,
                  color: color,
                ),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              formatMoney('KRW', krw),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: finaciInk,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              '목표일 예상 잔액',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: finaciMuted),
            ),
            if (gap != null) ...[
              const SizedBox(height: 10),
              Text(
                gap >= 0
                    ? '목표 ${formatMoney('KRW', target!)}보다 ${formatMoney('KRW', gap)} 여유'
                    : '목표 ${formatMoney('KRW', target!)}보다 ${formatMoney('KRW', -gap)} 부족',
              ),
            ],
          ],
        ),
      ),
    );
  }
}
