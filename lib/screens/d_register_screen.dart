// 화면 ② — 예정 항목 등록 (Form + 입력 검증 + POST /plannedPayments)
//          수정 모드: initial을 넘기면 같은 칸에 값을 채우고 PATCH /plannedPayments/{id}로 저장
// ┌──────── 디자인 가이드 대응표: ② 예정 항목 등록 (중간 D 빠른 기록을 대체) ────────────┐
// │ R-1 SegmentedButton(FormField)          수입·지출 선택            P07     │
// │ R-2 TextFormField                       항목 이름                 P02     │
// │ R-3 TextFormField(숫자)                  금액 · 원래 통화 기호      P02·P05 │
// │ R-4 DropdownButtonFormField             원래 통화                 P02·P06 │
// │ R-5 DropdownButtonFormField             분류                      P07     │
// │ R-6 TextFormField + showDatePicker       예정일                    P05     │
// │ R-7 SwitchListTile + 종료일               매월 반복 · 종료일         P07·P05 │
// │ R-8 FilledButton(저장 중 표시)            저장                      P01·P09 │
// └───────────────────────────────────────────────────────────────────────────┘
// 검증 규칙: 유형·이름·통화·분류·예정일 필수, 금액은 1 이상의 정수, 예정일은 기준일 다음 날 이후,
//           반복이면 종료일 필수이고 예정일보다 늦어야 한다. 잘못된 입력은 저장 요청을 보내지 않는다.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../forecast.dart';
import '../models.dart';
import '../planner_store.dart';
import '../widgets.dart';
import 'dark_pattern_demo.dart';

const registerCurrencies = ['KRW', 'VND', 'USD', 'EUR', 'JPY'];

const _categories = {
  'income': ['급여', '가족 지원', '장학금', '기타 수입'],
  'expense': ['주거', '보험', '학비', '통신', '교통', '기타 지출'],
};

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.initial});

  /// null이면 새 항목 등록(POST), 있으면 그 항목 수정(PATCH).
  final PlannedPayment? initial;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _date = TextEditingController();
  final _endDate = TextEditingController();

  // STATE: 입력 중 선택값 → 이 화면의 입력 칸에만 표시 (저장 전이라 setState)
  String? _type;
  String? _currency;
  String? _category;
  bool _monthly = false;
  String? _saveError;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    if (p != null) {
      // 수정 모드: 저장된 값을 그대로 채워서 바꿀 칸만 고치게 한다
      _type = p.type;
      // 목록에 없는 통화·분류도 비우지 않고 그대로 둔다(아래 선택지에 추가로 보여 줌)
      _currency = p.currency;
      _category = p.category;
      _name.text = p.name;
      _amount.text = p.amount.toString();
      _date.text = p.date;
      _monthly = p.repeat == PaymentRepeat.monthly;
      _endDate.text = p.endDate ?? '';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _date.dispose();
    _endDate.dispose();
    super.dispose();
  }

  DateTime _baseDate(BuildContext context) =>
      parseIsoDate(context.read<PlannerStore>().assumptions.baseDate);

  Future<void> _pickDate(
    TextEditingController controller,
    DateTime first,
  ) async {
    final current = DateTime.tryParse(controller.text);
    final picked = await showDatePicker(
      context: context,
      initialDate: current != null && !current.isBefore(first)
          ? current
          : first,
      firstDate: first,
      lastDate: DateTime(first.year + 5, 12, 31),
      helpText: '날짜 선택',
    );
    if (picked != null) {
      setState(() => controller.text = isoDate(picked));
    }
  }

  // ── 검증 함수 (test/register_validation_test.dart에서 같은 규칙을 확인) ──
  String? _validateName(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '항목 이름을 입력해 주세요.';
    if (text.length > 20) return '20자 이내로 입력해 주세요.';
    return null;
  }

  String? _validateAmount(String? value) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) return '금액을 입력해 주세요.';
    // 소수점을 지우고 저장하면 12.50이 1250이 되므로, 지우지 않고 막는다.
    if (raw.contains('.')) return '지금은 정수 금액만 저장할 수 있어요(소수점 미지원).';
    // 쉼표는 천 단위 구분(1,250,000)일 때만 허용한다. 12,50 같은 입력은 막는다.
    if (raw.contains(',') && !RegExp(r'^\d{1,3}(,\d{3})+$').hasMatch(raw)) {
      return '쉼표는 천 단위 구분에만 쓸 수 있어요. 예: 1,250,000';
    }
    final text = raw.replaceAll(',', '');
    final amount = int.tryParse(text);
    if (amount == null) return '숫자만 입력해 주세요.';
    if (amount <= 0) return '0보다 큰 금액을 입력해 주세요.';
    if (amount > 1000000000000) return '금액이 너무 큽니다.';
    return null;
  }

  String? _validateDate(String? value, DateTime base) {
    if (value == null || value.isEmpty) return '예정일을 선택해 주세요.';
    final date = DateTime.tryParse(value);
    if (date == null) return '날짜 형식이 올바르지 않습니다.';
    final day = DateTime.utc(date.year, date.month, date.day);
    if (!day.isAfter(base)) {
      return '기준일(${formatLongDate(isoDate(base))}) 다음 날부터 선택할 수 있어요.';
    }
    return null;
  }

  String? _validateEndDate(String? value) {
    if (!_monthly) return null;
    if (value == null || value.isEmpty) return '반복 종료일을 선택해 주세요.';
    final start = DateTime.tryParse(_date.text);
    final end = DateTime.tryParse(value);
    if (end == null) return '날짜 형식이 올바르지 않습니다.';
    if (start != null && !end.isAfter(start)) {
      return '종료일은 예정일보다 늦어야 해요.';
    }
    return null;
  }

  /// 저장 버튼은 화면 아래에 있으므로, 오류가 난 첫 칸이 보이게 올려 준다 (P09).
  void _showFirstError(BuildContext field) {
    // 오류 안내문이 그려져 높이가 바뀐 다음에 이동한다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!field.mounted) return;
      Scrollable.ensureVisible(
        field,
        alignment: 0.1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
      );
    });
  }

  Future<void> _save() async {
    setState(() => _saveError = null);
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      _showFirstError(invalid.first.context);
      return; // 잘못된 입력은 서버에 보내지 않는다 (P05)
    }
    final store = context.read<PlannerStore>();
    final draft = PaymentDraft(
      type: _type!,
      name: _name.text.trim(),
      category: _category!,
      amount: int.parse(_amount.text.replaceAll(',', '').trim()),
      currency: _currency!,
      date: _date.text,
      repeat: _monthly ? PaymentRepeat.monthly : PaymentRepeat.none,
      endDate: _monthly ? _endDate.text : null,
      source: widget.initial?.source ?? '직접 등록',
    );
    try {
      final initial = widget.initial;
      if (initial == null) {
        await store.addPayment(draft); // STATE: 저장 → ①·③·④·⑤ 갱신
      } else {
        await store.updatePayment(initial.id, draft); // STATE: 수정 → 같은 항목만 교체
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return; // 저장 중 뒤로 가면 화면이 없으므로 표시하지 않는다
      setState(() => _saveError = e.message); // R-8 P09: 입력은 그대로 두고 원인 표시
    }
  }

  InputDecoration _decoration(
    String label, {
    String? hint,
    Widget? prefix,
    Widget? suffix,
  }) => InputDecoration(
    errorMaxLines: 3,
    labelText: label,
    hintText: hint,
    prefixIcon: prefix,
    suffixIcon: suffix,
    filled: true,
    fillColor: finaciSurface,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: finaciBorder),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final saving = context.select<PlannerStore, bool>((s) => s.saving);
    final base = _baseDate(context);
    final symbol = switch (_currency) {
      'KRW' => '₩',
      'VND' => '₫',
      'USD' => r'$',
      'EUR' => '€',
      'JPY' => '¥',
      _ => null,
    };
    return Scaffold(
      backgroundColor: finaciCanvas,
      appBar: AppBar(title: Text(_editing ? '예정 항목 수정' : '예정 항목 등록')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              // 모든 칸이 화면 밖에서도 남아 있어야 검사와 이동이 되므로 ListView를 쓰지 않는다.
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _editing
                          ? (widget.initial?.repeat == PaymentRepeat.monthly
                                ? '매월 반복 항목이에요. 저장하면 이 회차만이 아니라 모든 회차가 함께 바뀌고, 목록과 전망도 다시 계산돼요.'
                                : '저장하면 이 항목의 값이 바뀌고, 목록과 전망이 새 값으로 다시 계산돼요.')
                          : '한 번 등록하면 전망에도 바로 반영돼요.',
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: finaciMuted),
                    ),
                    const SizedBox(height: 16),
                    FormField<String>(
                      initialValue: _type,
                      validator: (_) =>
                          _type == null ? '수입인지 지출인지 선택해 주세요.' : null,
                      builder: (field) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SegmentedButton<String>(
                            emptySelectionAllowed: true,
                            segments: const [
                              ButtonSegment(
                                value: 'income',
                                label: Text('수입'),
                                icon: Icon(Icons.south_west_rounded),
                              ),
                              ButtonSegment(
                                value: 'expense',
                                label: Text('지출'),
                                icon: Icon(Icons.north_east_rounded),
                              ),
                            ],
                            selected: {?_type},
                            onSelectionChanged: (value) {
                              setState(() {
                                _type = value.isEmpty ? null : value.first;
                                _category = null; // 유형에 맞는 분류만 보이게
                              });
                              field.didChange(_type);
                            },
                          ),
                          if (field.hasError)
                            Padding(
                              padding: const EdgeInsets.only(top: 6, left: 12),
                              child: Text(
                                field.errorText!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ), // R-1 P07
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _name,
                      textInputAction: TextInputAction.next,
                      maxLength: 20,
                      decoration: _decoration('항목 이름', hint: '예: 아르바이트 급여'),
                      validator: _validateName,
                    ), // R-2 P02
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextFormField(
                            controller: _amount,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9,.]'), // '.'도 받아서 검증에서 막는다
                              ),
                            ],
                            decoration: _decoration(
                              '금액',
                              hint: '원래 통화 금액',
                              prefix: symbol == null
                                  ? null
                                  : Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Text(symbol),
                                    ),
                            ),
                            validator: _validateAmount,
                          ), // R-3 P02 · P05
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: DropdownButtonFormField<String>(
                            initialValue: _currency,
                            decoration: _decoration('통화'),
                            items: [
                              for (final c in {
                                ...registerCurrencies,
                                ?widget.initial?.currency,
                              })
                                DropdownMenuItem(value: c, child: Text(c)),
                            ],
                            onChanged: (value) =>
                                setState(() => _currency = value),
                            validator: (value) =>
                                value == null ? '통화를 골라 주세요.' : null,
                          ), // R-4 P02 · P06
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      key: ValueKey(_type),
                      initialValue: _category,
                      decoration: _decoration(
                        '분류',
                        hint: _type == null ? '먼저 수입/지출을 선택' : null,
                      ),
                      items: [
                        for (final c in {
                          ...?_categories[_type],
                          if (_type == widget.initial?.type)
                            ?widget.initial?.category,
                        })
                          DropdownMenuItem(value: c, child: Text(c)),
                      ],
                      onChanged: (value) => setState(() => _category = value),
                      validator: (value) =>
                          value == null ? '분류를 골라 주세요.' : null,
                    ), // R-5 P07
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _date,
                      readOnly: true,
                      decoration: _decoration(
                        '예정일',
                        hint: 'YYYY-MM-DD',
                        suffix: const Icon(Icons.calendar_today_outlined),
                      ),
                      onTap: () =>
                          _pickDate(_date, base.add(const Duration(days: 1))),
                      validator: (value) => _validateDate(value, base),
                    ), // R-6 P05
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('매월 같은 날 반복'),
                      subtitle: const Text('반복하면 종료일까지 매달 전망에 반영해요.'),
                      value: _monthly,
                      onChanged: (value) => setState(() => _monthly = value),
                    ),
                    if (_monthly)
                      TextFormField(
                        controller: _endDate,
                        readOnly: true,
                        decoration: _decoration(
                          '반복 종료일',
                          hint: 'YYYY-MM-DD',
                          suffix: const Icon(Icons.event_outlined),
                        ),
                        onTap: () {
                          final start = DateTime.tryParse(_date.text);
                          _pickDate(
                            _endDate,
                            (start ?? base).add(const Duration(days: 1)),
                          );
                        },
                        validator: _validateEndDate,
                      ), // R-7 P07 · P05
                    const SizedBox(height: 14),
                    // 다크패턴 비교 (접힌 상태로 시작, 저장과 무관)
                    DarkPatternDemo(
                      plannedDate: _date.text.isEmpty ? null : _date.text,
                    ),
                    const SizedBox(height: 20),
                    if (_saveError != null)
                      Card(
                        color: finaciAccentSurface,
                        child: ListTile(
                          leading: const Icon(
                            Icons.error_outline_rounded,
                            color: finaciAccentText,
                          ),
                          title: const Text('저장하지 못했어요'),
                          subtitle: Text(_saveError!),
                        ),
                      ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: saving ? null : _save,
                      icon: saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_rounded),
                      label: Text(
                        saving ? '저장 중…' : (_editing ? '수정 저장' : '저장'),
                      ),
                    ), // R-8 P01 · P09
                    const SizedBox(height: 8),
                    Text(
                      localWrites
                          ? '연습 모드 · 새로고침하면 지워져요. 실제 정보는 넣지 마세요.'
                          : '저장하면 로컬 목업 서버(json-server)의 db.json에 기록돼요. 실제 은행·결제와는 연결되지 않습니다.',
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: finaciMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
