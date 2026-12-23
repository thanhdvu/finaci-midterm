// 화면 ① — 현금흐름 홈 (Provider: PlannerStore · GET /outlook, /plannedPayments, /demoAssumptions)
// ┌──────── 디자인 가이드 대응표: ① 현금흐름 홈 (중간 A를 유지·확장) ─────────────────┐
// │ A-1 AppBar + FinaciMascot                        finaci 제목줄         P04·P08 │
// │ A-2 LayoutBuilder + Card                        다중 통화 계좌 요약      P02·P08 │
// │ A-3 SegmentedButton                             실제/예상 선택         P01     │
// │ A-4 Card + Row/Container                        날짜별 예상 잔액(계산)  P01·P08 │
// │ A-5 CustomScrollView + ListTile                 전망에 반영된 예정 항목 P06·P07 │
// │ A-6 Card + FinaciMascot + Text                   전망 범위 안내         P01·P05·P08 │
// │ A-7 Card + LinearProgressIndicator             저축 목표 요약         P01·P02 │
// │ A-8 FilledButton → Navigator.push              ③ 목록 · ④ 전망 이동    P07     │
// │ A-9 TextButton → Navigator.push                ⑤ 급여 지연 비교       P07·P10 │
// │ A-10 FutureBuilder + 상태 위젯                 불러오기 상태          P01·P09 │
// │ A-11 NavigationBar                              하단 메뉴(+는 ② 등록)   P04·P07 │
// └───────────────────────────────────────────────────────────────────────────────┘
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../forecast.dart';
import '../models.dart';
import '../currency_menu.dart';
import '../planner_store.dart';
import '../routes.dart';
import '../widgets.dart';

enum _BalanceMode { forecast, actual }

class ListScreen extends StatefulWidget {
  const ListScreen({super.key});

  @override
  State<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends State<ListScreen> {
  // STATE: 실제/예상 보기 → A-3 선택 표시, A-4 금액과 막대 (화면 안 상태라 setState)
  _BalanceMode _mode = _BalanceMode.forecast;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PlannerStore>();
    return Scaffold(
      backgroundColor: finaciCanvas,
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FinaciMascot(size: 34),
            SizedBox(width: 6),
            Text('finaci'),
          ],
        ), // A-1 P04 · P08
        centerTitle: false,
        actions: [
          const CurrencyMenu(),
          IconButton(
            tooltip: '새로 불러오기',
            onPressed: store.reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<PlannerData>(
        future: store.loadFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LoadingView(label: '현금흐름을 불러오는 중…'); // A-10 P01
          }
          if (snapshot.hasError) {
            return ErrorView(
              title: '현금흐름을 불러오지 못했습니다.',
              message: '${snapshot.error}',
              onRetry: store.reload,
            ); // A-10 P09
          }
          final outlook = store.outlook;
          final forecast = store.forecast();
          if (outlook == null || forecast == null) {
            return const EmptyView(
              message: '표시할 현금흐름이 없습니다.\n목업 서버의 db.json을 확인해 주세요.',
            ); // A-10 P01
          }
          return _HomeContent(
            data: outlook,
            forecast: forecast,
            rateLabel: store.assumptions.rateLabel,
            mode: _mode,
            onModeChanged: (mode) => setState(() => _mode = mode),
          );
        },
      ),
      // STATE: 현재 경로 → A-11 선택 표시
      bottomNavigationBar: FinaciBottomNavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (i) => onBottomDestination(context, i, 0),
      ), // A-11 P04 · P07
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({
    required this.data,
    required this.forecast,
    required this.rateLabel,
    required this.mode,
    required this.onModeChanged,
  });

  final OutlookSnapshot data;
  final Forecast forecast;
  final String rateLabel;
  final _BalanceMode mode;
  final ValueChanged<_BalanceMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      // Adaptive: the page uses available width, not a device-type check.
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        final overview = _ForecastCard(
          data: data,
          forecast: forecast,
          rateLabel: rateLabel,
          mode: mode,
          onModeChanged: onModeChanged,
        );
        final payments = _UpcomingPaymentsCard(forecast: forecast);
        final goal = _SavingsGoalCard(
          goal: data.goal,
          projectedKrw: forecast.projectedKrw,
        );
        final scope = _ForecastScopeCard(rateLabel: rateLabel);
        const actions = Column(
          children: [_HomeActions(), SizedBox(height: 12), _AddAccountCard()],
        );

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('내 현금흐름', style: textTheme.headlineMedium),
                        const SizedBox(height: 4),
                        Text(
                          '예시 데이터',
                          style: textTheme.bodySmall?.copyWith(
                            color: finaciMuted,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _BalanceCards(balances: data.balances), // A-2 P02 · P08
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  sliver: SliverToBoxAdapter(
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 6,
                                child: Column(
                                  children: [
                                    overview,
                                    const SizedBox(height: 12),
                                    payments,
                                  ],
                                ),
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                flex: 4,
                                child: Column(
                                  children: [
                                    goal,
                                    const SizedBox(height: 12),
                                    scope,
                                    const SizedBox(height: 12),
                                    actions,
                                  ],
                                ),
                              ),
                            ],
                          )
                        : Column(
                            children: [
                              overview,
                              const SizedBox(height: 12),
                              payments,
                              const SizedBox(height: 12),
                              goal,
                              const SizedBox(height: 12),
                              scope,
                              const SizedBox(height: 12),
                              actions,
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BalanceCards extends StatelessWidget {
  const _BalanceCards({required this.balances});
  final List<CurrencyBalance> balances;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760
            ? 3
            : constraints.maxWidth >= 320
            ? 2
            : 1;
        final itemWidth = (constraints.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final balance in balances)
              SizedBox(
                width: itemWidth,
                height: 96,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 19,
                              color: finaciOlive,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              '${balance.currency} 계좌',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: finaciInk,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            context.money(balance.currency, balance.amount),
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: finaciInk,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 예시 계좌 추가 타일. 핵심 숫자를 가리지 않게 화면 아래에 둔다.
class _AddAccountCard extends StatelessWidget {
  const _AddAccountCard();

  @override
  Widget build(BuildContext context) => Card(
    color: finaciSage,
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: const Icon(Icons.add_circle_outline, color: finaciPrimary),
      title: const Text('계좌 추가'),
      trailing: const Icon(Icons.chevron_right_rounded, color: finaciPrimary),
      onTap: () => ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('수업용 예시예요. 실제 계좌는 추가되지 않습니다.')),
      ),
    ),
  );
}

class _ForecastCard extends StatelessWidget {
  const _ForecastCard({
    required this.data,
    required this.forecast,
    required this.rateLabel,
    required this.mode,
    required this.onModeChanged,
  });

  final OutlookSnapshot data;
  final Forecast forecast;
  final String rateLabel;
  final _BalanceMode mode;
  final ValueChanged<_BalanceMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final isForecast = mode == _BalanceMode.forecast;
    // 예상: 예정 항목에서 계산한 막대 · 실제: 서버에 기록된 과거 잔액(고정 예시)
    final points = isForecast ? _barsFrom(forecast) : data.actualTimeline;
    final balance = isForecast ? forecast.projectedKrw : forecast.currentKrw;
    final text = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      // 카드 자체가 버튼: 누르면 ④ 전망 상세. 안쪽의 선택 버튼·막대는 자기 동작을 한다.
      child: InkWell(
        key: const ValueKey('forecast-card'),
        onTap: () => openForecast(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isForecast ? '목표일 예상 잔액' : '현재 잔액',
                      style: text.titleMedium,
                    ),
                  ),
                  Text(
                    '자세히',
                    style: text.labelLarge?.copyWith(color: finaciPrimary),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: finaciPrimary),
                ],
              ),
              Text(
                isForecast
                    ? '${formatLongDate(isoDate(forecast.goalDate))} · ${context.watch<PlannerStore>().displayCurrency ?? 'KRW'} 환산'
                    : '기준일까지 실제 · 예시 기록',
                style: text.bodySmall?.copyWith(color: finaciMuted),
              ),
              const SizedBox(height: 8),
              Semantics(
                label: isForecast
                    ? '목표일 예상 잔액 ${context.money('KRW', balance)}, 보장 잔액 아님'
                    : '현재 잔액 ${context.money('KRW', balance)}',
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    context.money('KRW', balance),
                    style: text.displaySmall?.copyWith(
                      color: finaciInk,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              if (isForecast)
                Text(
                  '지금 ${context.money('KRW', forecast.currentKrw)} · 보장 금액 아님',
                  style: text.titleMedium?.copyWith(color: finaciAccentText),
                ), // A-4 P01 · P05
              const _ChangeNotice(),
              const SizedBox(height: 14),
              SegmentedButton<_BalanceMode>(
                segments: const [
                  ButtonSegment(
                    value: _BalanceMode.forecast,
                    label: Text('예상'),
                  ),
                  ButtonSegment(value: _BalanceMode.actual, label: Text('실제')),
                ],
                selected: {mode},
                onSelectionChanged: (selected) => onModeChanged(selected.first),
              ), // A-3 P01
              const SizedBox(height: 14),
              _TimelineBars(
                points: points,
                forecast: isForecast ? forecast : null,
              ), // A-4 P01 · P08
              const SizedBox(height: 6),
              Text(
                '막대를 누르면 그날의 내역을 볼 수 있어요.',
                style: text.bodySmall?.copyWith(color: finaciMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 저장 직후 예상 잔액이 얼마에서 얼마로 바뀌었는지 보여 준다.
/// 왜 움직이나: 숫자만 바뀌면 저장이 반영됐는지 놓치기 쉽다.
/// 동작 줄이기를 켜면 같은 내용을 애니메이션 없이 보여 준다.
class _ChangeNotice extends StatelessWidget {
  const _ChangeNotice();

  @override
  Widget build(BuildContext context) {
    final change = context.select<PlannerStore, BalanceChange?>(
      (s) => s.lastChange,
    );
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    final diff = change == null ? 0 : change.after - change.before;
    return AnimatedSwitcher(
      duration: duration,
      child: change == null
          ? const SizedBox(width: double.infinity)
          : AnimatedContainer(
              key: ValueKey('${change.name}-${change.before}-${change.after}'),
              duration: duration,
              width: double.infinity,
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              decoration: BoxDecoration(
                color: finaciCream,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        '${change.name} 저장 (${'${diff < 0 ? '−' : '+'}${context.money('KRW', diff.abs())}'})\n${context.money('KRW', change.before)} → ${context.money('KRW', change.after)}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '변화 알림 닫기',
                    onPressed: context.read<PlannerStore>().dismissChange,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),
    );
  }
}

/// 막대 하나를 누르면 그 날짜의 잔액과, 직전 막대 이후의 수입·지출을 보여 준다.
void _showPointSheet(
  BuildContext context,
  BalancePoint bar,
  Forecast? forecast,
  int index,
) {
  final point = forecast?.points[index];
  final lines = point == null || index == 0
      ? const <ForecastLine>[]
      : forecast!.included
            .where(
              (l) =>
                  l.date.isAfter(forecast.points[index - 1].date) &&
                  !l.date.isAfter(point.date),
            )
            .toList();
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final text = Theme.of(context).textTheme;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              Text(
                point == null
                    ? '${bar.label} 실제 잔액(예시 기록)'
                    : '${formatLongDate(isoDate(point.date))} 예상 잔액',
                style: text.titleMedium,
              ),
              Text(
                context.money('KRW', point?.krw ?? bar.amount),
                style: text.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (point != null && index == 0) const Text('기준일의 현재 잔액이에요.'),
              if (point != null && index > 0) ...[
                const SizedBox(height: 8),
                Text('직전 막대 이후 ${lines.length}건', style: text.labelLarge),
                for (final line in lines)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(line.payment.name),
                    subtitle: Text(formatShortDate(isoDate(line.date))),
                    trailing: Text(
                      '${line.krw! < 0 ? '−' : '+'}${context.money('KRW', line.krw!.abs())}',
                    ),
                  ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _TimelineBars extends StatelessWidget {
  const _TimelineBars({required this.points, this.forecast});
  final List<BalancePoint> points;

  /// 예상 보기일 때만 값이 있다. 막대를 눌렀을 때 내역을 찾는다.
  final Forecast? forecast;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 142,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (index, point) in points.indexed)
            Expanded(
              child: Tooltip(
                message: '${point.label} ${context.money('KRW', point.amount)}',
                child: InkWell(
                  key: ValueKey('bar-$index'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _showPointSheet(context, point, forecast, index),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          height: point.barHeight.toDouble(),
                          decoration: BoxDecoration(
                            color: index == points.length - 1
                                ? finaciPositive
                                : finaciOlive.withValues(alpha: 0.82),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          point.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(
                            context,
                          ).textTheme.labelSmall?.copyWith(color: finaciMuted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

List<BalancePoint> _barsFrom(Forecast forecast) {
  final max = forecast.points.fold<int>(1, (m, p) => p.krw > m ? p.krw : m);
  return [
    for (final (index, point) in forecast.points.indexed)
      BalancePoint(
        label: index == 0
            ? '기준일'
            : '${point.date.month.toString().padLeft(2, '0')}/${point.date.day.toString().padLeft(2, '0')}',
        amount: point.krw,
        barHeight: point.krw <= 0
            ? 4
            : (point.krw / max * 100).round().clamp(4, 100),
      ),
  ];
}

class _UpcomingPaymentsCard extends StatelessWidget {
  const _UpcomingPaymentsCard({required this.forecast});
  final Forecast forecast;

  @override
  Widget build(BuildContext context) {
    final upcoming = forecast.included.take(3).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '전망에 반영된 예정 항목',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const Icon(Icons.link_rounded, color: finaciPositive, size: 20),
                const SizedBox(width: 6),
                Text(
                  '반영 ${forecast.included.length} · 제외 ${forecast.excluded.length}',
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: finaciPositive),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (upcoming.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('목표일 전에 예정된 항목이 없어요. + 버튼으로 등록해 보세요.'),
              ),
            for (final line in upcoming)
              _PaymentTile(line: line), // A-5 P06 · P07
            TextButton(
              onPressed: () => openPaymentList(context),
              child: const Text('예정 항목 전체 보기'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({required this.line});
  final ForecastLine line;

  @override
  Widget build(BuildContext context) {
    final payment = line.payment;
    final income = payment.isIncome;
    final color = income ? finaciPositive : finaciAccentText;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: () => openForecast(context, focusKey: line.key),
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.12),
        child: Icon(
          income ? Icons.south_west_rounded : Icons.north_east_rounded,
          color: color,
          size: 20,
          semanticLabel: income ? '수입' : '지출',
        ),
      ),
      title: Text(
        payment.name,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${formatShortDate(isoDate(line.date))} · ${payment.source}',
      ),
      trailing: Text(
        '${income ? '+' : '−'}${context.money(payment.currency, payment.amount)}',
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _SavingsGoalCard extends StatelessWidget {
  const _SavingsGoalCard({required this.goal, required this.projectedKrw});
  final SavingsGoal goal;
  final int projectedKrw;

  @override
  Widget build(BuildContext context) {
    final gap = projectedKrw - goal.targetAmount;
    return Card(
      color: finaciSage,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.flag_outlined, color: finaciPositive),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '저축 목표',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  '목표 1개',
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: finaciPositive),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              goal.name,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              '${context.money(goal.currency, goal.savedAmount)} / ${context.money(goal.currency, goal.targetAmount)}',
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: goal.progress,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
              backgroundColor: Colors.white,
              color: finaciPositive,
              semanticsLabel: '저축 목표 진행률',
              semanticsValue: '${(goal.progress * 100).round()}%',
            ), // A-7 P01 · P02
            const SizedBox(height: 8),
            Text(
              goal.currency == 'KRW'
                  ? (gap >= 0
                        ? '예상 잔액 기준 목표보다 ${context.money('KRW', gap)} 여유'
                        : '예상 잔액 기준 목표까지 ${context.money('KRW', -gap)} 부족')
                  : '목표일 ${formatLongDate(goal.dueDate)}',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: finaciInk),
            ),
            Text(
              '목표일 ${formatLongDate(goal.dueDate)} · 목표 금액은 예시 데이터',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: finaciMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _ForecastScopeCard extends StatelessWidget {
  const _ForecastScopeCard({required this.rateLabel});
  final String rateLabel;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      color: finaciAccentSurface,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: const FinaciMascot(size: 36),
        subtitle: Text(
          '마스코트는 생성형 AI로 만든 이미지예요',
          style: text.labelSmall?.copyWith(color: finaciMuted),
        ),
        title: Text(
          '무엇이 전망에 들어가나요?',
          style: text.titleSmall?.copyWith(
            color: finaciPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        children: [
          Text(
            '등록한 예정 수입·지출 중 목표일 전 항목만 더해요. 외화는 $rateLabel 같은 고정 예시 환율로 환산합니다. 변동 지출, 환율 변화, 환전 수수료와 미입력 항목은 제외했어요.',
            style: text.bodySmall?.copyWith(color: finaciInk),
          ),
        ],
      ),
    ); // A-6 P01 · P05 · P08
  }
}

class _HomeActions extends StatelessWidget {
  const _HomeActions();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: () => openRegister(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('예정 항목 등록'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => openForecast(context),
            icon: const Icon(Icons.insights_outlined),
            label: const Text('목표일 전망 근거 보기'),
          ), // A-8 P07
          TextButton.icon(
            onPressed: () => openDelayCompare(context),
            icon: const Icon(Icons.compare_arrows_rounded),
            label: const Text('급여 지연 상황 비교'),
          ), // A-9 P07 · P10
        ],
      ),
    );
  }
}
