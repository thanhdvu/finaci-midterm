// 화면 ③ — 예정 항목 목록 (Provider: PlannerStore · FutureBuilder)
// ┌──────── 디자인 가이드 대응표: ③ 예정 항목 목록 (중간 B를 유지·확장) ─────────────┐
// │ B-1 AppBar + BackButton                       예정 항목              P03·P04 │
// │ B-2 DefaultTabController + TabBar             7일·30일·목표일까지    P07     │
// │ B-3 ListView + Card + ListTile                날짜별 예정 항목·반영 상태 P02·P06·P07│
// │ B-4 FilterChip                                전체·수입·지출          P07·P08 │
// │ B-5 Card + ListTile                           전망 포함/제외 기준     P01·P05 │
// │ B-6 Card + Text                               목표일 예상 잔액(계산)  P01     │
// │ B-7 FutureBuilder + 상태 위젯                 불러오기 상태           P01·P09 │
// │ B-8 FloatingActionButton → ②                  예정 항목 등록          P07     │
// │ B-9 NavigationBar                              하단 메뉴               P04·P07 │
// └──────────────────────────────────────────────────────────────────────────────┘
// 기간은 기준일(demoAssumptions.baseDate)부터 날짜로 계산한다. 중간의 visibleIn 고정값은 쓰지 않는다.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../forecast.dart';
import '../models.dart';
import '../currency_menu.dart';
import '../planner_store.dart';
import '../routes.dart';
import '../widgets.dart';

enum _ScheduleRange {
  sevenDays('7일', 7),
  thirtyDays('30일', 30),
  goalDate('목표일까지', null);

  const _ScheduleRange(this.label, this.days);
  final String label;
  final int? days;
}

enum _PaymentFilter { all, income, expense }

class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  // STATE: 항목 필터 → B-4 선택 표시, B-3 목록 (화면 안 상태라 setState)
  _PaymentFilter _filter = _PaymentFilter.all;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PlannerStore>();
    return DefaultTabController(
      length: _ScheduleRange.values.length,
      initialIndex: _ScheduleRange.goalDate.index,
      child: Scaffold(
        backgroundColor: finaciCanvas,
        appBar: AppBar(
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FinaciMascot(size: 30),
              SizedBox(width: 6),
              Text('예정 항목'),
            ],
          ), // B-1 P03 · P04
          actions: const [CurrencyMenu()],
          bottom: TabBar(
            tabs: [
              for (final range in _ScheduleRange.values) Tab(text: range.label),
            ],
          ), // B-2 P07
        ),
        body: FutureBuilder<PlannerData>(
          future: store.loadFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LoadingView(label: '예정 항목을 불러오는 중…'); // B-7 P01
            }
            if (snapshot.hasError) {
              return ErrorView(
                title: '예정 항목을 불러오지 못했습니다.',
                message: '${snapshot.error}',
                onRetry: store.reload,
              ); // B-7 P09
            }
            final forecast = store.forecast();
            if (forecast == null || store.payments.isEmpty) {
              return const EmptyView(
                message: '등록된 예정 항목이 없습니다.\n아래 + 버튼으로 첫 항목을 등록해 보세요.',
              ); // B-7 P01
            }
            return LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 760;
                return TabBarView(
                  children: [
                    for (final range in _ScheduleRange.values)
                      _RangePage(
                        range: range,
                        forecast: forecast,
                        highlightId: store.lastAddedId,
                        filter: _filter,
                        wide: wide,
                        onFilterChanged: (filter) =>
                            setState(() => _filter = filter),
                      ),
                  ],
                );
              },
            );
          },
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => openRegister(context),
          icon: const Icon(Icons.add_rounded),
          label: const Text('등록'),
          tooltip: '예정 항목 등록',
        ), // B-8 P07
        bottomNavigationBar: FinaciBottomNavigationBar(
          selectedIndex: 1,
          onDestinationSelected: (i) => onBottomDestination(context, i, 1),
        ), // B-9 P04 · P07
      ),
    );
  }
}

class _RangePage extends StatelessWidget {
  const _RangePage({
    required this.range,
    required this.forecast,
    required this.highlightId,
    required this.filter,
    required this.wide,
    required this.onFilterChanged,
  });

  final _ScheduleRange range;
  final Forecast forecast;
  final int? highlightId;
  final _PaymentFilter filter;
  final bool wide;
  final ValueChanged<_PaymentFilter> onFilterChanged;

  bool _matchesFilter(ForecastLine line) => switch (filter) {
    _PaymentFilter.all => true,
    _PaymentFilter.income => line.payment.isIncome,
    _PaymentFilter.expense => !line.payment.isIncome,
  };

  @override
  Widget build(BuildContext context) {
    final base = forecast.baseDate;
    final days = range.days;
    final end = days == null
        ? forecast.goalDate
        : base.add(Duration(days: days));
    final upcoming = forecast.lines
        .where((l) => l.date.isAfter(base) && !l.date.isAfter(end))
        .where(_matchesFilter)
        .toList();
    final afterGoal = range == _ScheduleRange.goalDate
        ? forecast.lines
              .where((l) => l.status == LineStatus.afterGoal)
              .where(_matchesFilter)
              .toList()
        : const <ForecastLine>[];

    final list = Column(
      children: [
        _PaymentsList(
          title: '날짜별 예정 항목',
          lines: upcoming,
          highlightId: highlightId,
          emptyMessage: '이 기간에는 해당 유형의 항목이 없습니다.',
        ),
        if (afterGoal.isNotEmpty) ...[
          const SizedBox(height: 12),
          _PaymentsList(
            title: '목표일 이후 · 전망에서 제외',
            lines: afterGoal,
            highlightId: highlightId,
            emptyMessage: '',
          ),
        ],
      ],
    );
    final notes = _OutlookNotes(forecast: forecast);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Text(
              range == _ScheduleRange.goalDate
                  ? '목표일까지의 예정 흐름'
                  : '${range.label} 예정 흐름',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              range == _ScheduleRange.goalDate
                  ? '기준일 ${formatLongDate(isoDate(base))}부터 목표일 ${formatLongDate(isoDate(forecast.goalDate))}까지 등록한 항목이에요.'
                  : '기준일 ${formatLongDate(isoDate(base))}부터 ${range.label} 안에 예정된 항목이에요.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: finaciMuted),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              children: [
                _filterChip('전체', _PaymentFilter.all),
                _filterChip('수입', _PaymentFilter.income),
                _filterChip('지출', _PaymentFilter.expense),
              ],
            ), // B-4 P07 · P08
            const SizedBox(height: 14),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: list),
                  const SizedBox(width: 18),
                  Expanded(flex: 4, child: notes),
                ],
              )
            else ...[
              list,
              const SizedBox(height: 12),
              notes,
            ],
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String label, _PaymentFilter value) => FilterChip(
    label: Text(label),
    selected: filter == value,
    onSelected: (_) => onFilterChanged(value),
  );
}

class _PaymentsList extends StatelessWidget {
  const _PaymentsList({
    required this.title,
    required this.lines,
    required this.highlightId,
    required this.emptyMessage,
  });

  final String title;
  final List<ForecastLine> lines;
  final int? highlightId;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: EmptyView(message: emptyMessage),
        ),
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          for (final line in lines) ...[
            PaymentLineTile(
              line: line,
              highlighted: line.payment.id == highlightId,
              onTap: () => openForecast(context, focusKey: line.key),
              onEdit: () => openEdit(context, line.payment),
            ), // B-3 P02 · P06 · P07
            if (line != lines.last) const Divider(height: 1, indent: 72),
          ],
        ],
      ),
    );
  }
}

/// ③과 ④가 같은 모양으로 쓰는 예정 항목 한 줄 (P04 일관성 · P06 재인)
class PaymentLineTile extends StatelessWidget {
  const PaymentLineTile({
    super.key,
    required this.line,
    this.highlighted = false,
    this.showKrw = false,
    this.onTap,
    this.onEdit,
  });

  final ForecastLine line;
  final bool highlighted;
  final bool showKrw;
  final VoidCallback? onTap;

  /// ③ 목록에서만 넘긴다: ② 수정 모드(PATCH)를 연다.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final payment = line.payment;
    final income = payment.isIncome;
    final color = income ? finaciPositive : finaciAccentText;
    final statusText = line.included ? '전망 반영' : '전망 제외';
    final amount =
        '${income ? '+' : '−'}${context.money(payment.currency, payment.amount)}';
    final krw = line.krw;
    return Semantics(
      label:
          '${payment.name}, ${formatShortDate(isoDate(line.date))}, ${income ? '수입' : '지출'} $amount, $statusText',
      excludeSemantics: onEdit == null, // 수정 버튼은 화면 읽기에서도 따로 누를 수 있게
      button: onTap != null,
      child: ListTile(
        tileColor: highlighted ? finaciCream : null,
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(
            income ? Icons.south_west_rounded : Icons.north_east_rounded,
            color: color,
          ),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                payment.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (highlighted) ...[
              const SizedBox(width: 6),
              const _Badge(text: '방금 등록', color: finaciAccentText),
            ],
          ],
        ),
        subtitle: Text(
          [
            line.moved
                ? '${formatShortDate(isoDate(line.originalDate))} → ${formatShortDate(isoDate(line.date))}'
                : formatShortDate(isoDate(line.date)),
            payment.currency,
            payment.category,
            if (payment.repeat.name == 'monthly') '매월',
            statusText,
          ].join(' · '),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amount,
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
                if (showKrw &&
                    krw != null &&
                    payment.currency != 'KRW' &&
                    context.watch<PlannerStore>().displayCurrency == null)
                  Text(
                    '≈ ${formatSignedKrw(krw)}',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: finaciMuted),
                  ),
              ],
            ),
            if (onEdit != null)
              IconButton(
                tooltip: payment.repeat == PaymentRepeat.monthly
                    ? '${payment.name} 수정 (매월 반복 전체)'
                    : '${payment.name} 수정 (${formatShortDate(payment.date)})',
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w700),
    ),
  );
}

class _OutlookNotes extends StatelessWidget {
  const _OutlookNotes({required this.forecast});
  final Forecast forecast;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => openForecast(context),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '목표일 예상 잔액',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.money('KRW', forecast.projectedKrw),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: finaciInk,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatLongDate(isoDate(forecast.goalDate))} · 반영 ${forecast.included.length}건 · 근거 보기 →',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: finaciMuted),
                  ),
                ],
              ),
            ),
          ),
        ), // B-6 P01
        const SizedBox(height: 12),
        const Card(
          color: finaciAccentSurface,
          child: ListTile(
            leading: Icon(Icons.info_outline_rounded, color: finaciAccentText),
            title: Text('전망에 포함되는 범위'),
            subtitle: Text('목표일 전 예정 항목만 더해요. 보장 잔액이 아닙니다.'),
          ),
        ), // B-5 P01 · P05
      ],
    );
  }
}
