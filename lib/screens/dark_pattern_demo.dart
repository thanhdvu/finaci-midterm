// ② 등록 화면 안의 "다크패턴 예시" 비교 패널 (기말 강조 요소 4)
//
// 유형: 미리 체크된 선택 (pre-checked option)
//   왼쪽  다크패턴 예시: '매월 반복'이 처음부터 켜져 있고, 설명은 작고 흐리다.
//   오른쪽 정직한 버전: 처음엔 꺼져 있고, 켜면 다음에 다시 빠져나갈 날짜를 그대로 보여 준다.
// 이 패널은 처음엔 접혀 있고, 체크를 바꿔도 저장(POST)·상태 저장소(PlannerStore)·실제 입력 칸에
// 아무 영향이 없다. 체크 상태는 이 위젯 안의 setState로만 둔다.
import 'package:flutter/material.dart';

import '../forecast.dart';
import '../widgets.dart';

class DarkPatternDemo extends StatefulWidget {
  const DarkPatternDemo({super.key, this.plannedDate});

  /// 사용자가 실제 입력 칸에서 고른 예정일(YYYY-MM-DD). 없으면 null.
  final String? plannedDate;

  @override
  State<DarkPatternDemo> createState() => _DarkPatternDemoState();
}

class _DarkPatternDemoState extends State<DarkPatternDemo> {
  // STATE: 비교용 체크 → 이 패널에서만 보인다 (저장과 무관해서 setState)
  bool _darkChecked = true; // 다크패턴: 미리 체크됨
  bool _honestChecked = false; // 정직한 버전: 기본은 꺼짐

  /// 예정일 한 달 뒤 같은 날 (그 달에 없는 날이면 말일).
  String? get _nextDate {
    final start = DateTime.tryParse(widget.plannedDate ?? '');
    if (start == null) return null;
    final lastDay = DateTime.utc(start.year, start.month + 2, 0).day;
    final day = start.day > lastDay ? lastDay : start.day;
    return isoDate(DateTime.utc(start.year, start.month + 1, day));
  }

  @override
  Widget build(BuildContext context) {
    final next = _nextDate;
    final textTheme = Theme.of(context).textTheme;

    final dark = _DemoCard(
      label: '다크패턴 예시',
      labelColor: finaciAccentText,
      background: finaciAccentSurface,
      child: CheckboxListTile(
        key: const ValueKey('dark-pattern-checkbox'),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _darkChecked,
        onChanged: (v) => setState(() => _darkChecked = v ?? false),
        title: const Text('매월 반복'),
        subtitle: Text(
          '* 체크를 풀지 않으면 매달 같은 금액이 지출로 계속 잡힙니다.',
          style: textTheme.bodySmall?.copyWith(
            fontSize: 10,
            color: finaciMuted.withValues(alpha: 0.6),
          ),
        ),
      ),
    );

    final honest = _DemoCard(
      label: '정직한 버전',
      labelColor: finaciPrimary,
      background: finaciSage,
      child: CheckboxListTile(
        key: const ValueKey('honest-checkbox'),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _honestChecked,
        onChanged: (v) => setState(() => _honestChecked = v ?? false),
        title: const Text('매월 같은 날 반복'),
        subtitle: Text(
          next == null
              ? '켜면 매달 같은 금액이 다시 지출로 잡혀요. 예정일을 고르면 다음 날짜를 보여 드려요.'
              : '켜면 다음 달 $next에도 같은 금액이 다시 지출로 잡혀요.',
          style: textTheme.bodyMedium,
        ),
      ),
    );

    return Card(
      margin: EdgeInsets.zero,
      color: finaciSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: finaciBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: const ValueKey('dark-pattern-demo'),
        initiallyExpanded: false, // 기본은 접힘: 예시를 보고 싶은 사람만 연다
        leading: const Icon(Icons.visibility_outlined),
        title: const Text('다크패턴 예시 보기'),
        subtitle: const Text('설명용 비교 · 저장되지 않아요'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              // 넓으면 나란히, 좁으면 위아래로 놓는다.
              if (constraints.maxWidth >= 520) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: dark),
                    const SizedBox(width: 10),
                    Expanded(child: honest),
                  ],
                );
              }
              return Column(
                children: [dark, const SizedBox(height: 10), honest],
              );
            },
          ),
          const SizedBox(height: 10),
          Text(
            '왼쪽은 처음부터 체크되어 있고 중요한 내용이 작은 글씨에 숨어 있어요. '
            '읽지 않고 넘어가면 원하지 않은 반복 지출이 매달 전망에 더해집니다. '
            '이 앱의 실제 입력 칸은 오른쪽처럼 기본값이 꺼져 있어요.',
            style: textTheme.bodySmall?.copyWith(color: finaciMuted),
          ),
        ],
      ),
    );
  }
}

class _DemoCard extends StatelessWidget {
  const _DemoCard({
    required this.label,
    required this.labelColor,
    required this.background,
    required this.child,
  });

  final String label;
  final Color labelColor;
  final Color background;
  final Widget child;

  @override
  // ListTile의 눌림 효과가 보이도록 배경은 Container가 아니라 Material로 칠한다.
  Widget build(BuildContext context) => Material(
    color: background,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: labelColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          child,
        ],
      ),
    ),
  );
}
