// 표시 통화 선택 — AppBar의 작은 버튼 (사용자 테스트 2차 의견: 언어 선택처럼 작게).
//   원래 통화: 계좌·항목이 자기 통화 그대로
//   KRW · VND · USD: 화면의 모든 금액을 한 통화로 바꿔 표시 (저장된 값은 바뀌지 않는다)
// KRW·VND는 전망과 같은 고정 예시 환율, USD는 외부 공개 API(open.er-api.com)의 오늘 환율.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'planner_store.dart';
import 'widgets.dart';

const _original = '원래';
const _retry = '다시';

/// 화면에 보이는 금액. 선택한 표시 통화를 따른다.
extension MoneyText on BuildContext {
  String money(String currency, int amount) =>
      watch<PlannerStore>().money(currency, amount);
}

class CurrencyMenu extends StatelessWidget {
  const CurrencyMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PlannerStore>();
    final text = Theme.of(context).textTheme;
    final usd = store.krwPerUsd;
    return PopupMenuButton<String>(
      tooltip: '표시 통화 바꾸기',
      initialValue: store.displayCurrency ?? _original,
      onSelected: (value) => value == _retry
          ? store.loadUsdRate()
          : store.setDisplayCurrency(value == _original ? null : value),
      itemBuilder: (context) => [
        const PopupMenuItem(value: _original, child: Text('원래 통화')),
        const PopupMenuItem(value: 'KRW', child: Text('KRW ₩')),
        const PopupMenuItem(value: 'VND', child: Text('VND ₫')),
        PopupMenuItem(
          value: 'USD',
          enabled: usd != null,
          child: const Text('USD \$'),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          enabled: false,
          child: Text(
            usd == null
                ? '환율을 받지 못했어요'
                : '오늘 \$1 ≈ ${formatApprox('KRW', usd)}\nopen.er-api.com',
            style: text.bodySmall?.copyWith(color: finaciMuted),
          ),
        ),
        if (usd == null)
          const PopupMenuItem(value: _retry, child: Text('환율 다시 받기')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.currency_exchange_rounded,
              size: 18,
              color: finaciPrimary,
            ),
            const SizedBox(width: 4),
            Text(store.displayCurrency ?? _original, style: text.labelLarge),
            const Icon(Icons.arrow_drop_down_rounded, color: finaciPrimary),
          ],
        ),
      ),
    );
  }
}
