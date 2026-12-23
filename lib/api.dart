// 데이터 요청 — 모든 네트워크 요청은 이 파일 안에 둔다.
//
// 기말(v2): json-server에서 GET과 POST(/plannedPayments)를 쓴다.
//   GET  /outlook          현재 잔액, 실제 기록, 저축 목표
//   GET  /plannedPayments  예정 수입·지출 (② 등록 결과 포함)
//   GET  /demoAssumptions  기준일·목표일·고정 예시 환율
//   POST /plannedPayments  ② 예정 항목 등록 (json-server가 id를 붙여 db.json에 저장)
//   PATCH /plannedPayments/{id}  ② 수정 모드 (보낸 필드만 바꾸고 id는 그대로)
// 외부 공개 API: https://open.er-api.com/v6/latest/{BASE} (키 없음, 참고 환율만)
//
// 서버 주소 (코드 수정 없이 실행할 때 바꾼다):
//   기본값  Android 에뮬레이터 → http://10.0.2.2:3000   그 외(Chrome·Windows·iOS 시뮬레이터) → http://localhost:3000
//   실기기  flutter run --dart-define=API_BASE=http://<PC_IPv4>:3000   (같은 Wi-Fi의 PC IP)
//   배포    flutter build web --dart-define=API_BASE=https://<프로젝트>.vercel.app/api   (읽기 전용: 등록은 403)
//
// 발표·데모용 상태 스위치:
//   --dart-define=DEMO_STATE=loading → 3초 늦게 응답 (로딩 상태)
//   --dart-define=DEMO_STATE=error   → GET 항상 실패 (오류 상태 + 다시 시도)
//   --dart-define=DEMO_STATE=empty   → 빈 목록 (빈 상태)
//   --dart-define=DEMO_STATE=rate-error → 환율 API만 실패 (원금·전망은 유지)
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

const _apiBaseOverride = String.fromEnvironment('API_BASE');

/// json-server 주소. API_BASE를 넘기면 그 값, 아니면 실행 대상에 맞는 기본값.
String get apiBase {
  if (_apiBaseOverride.isNotEmpty) {
    if (kIsWeb && _apiBaseOverride.startsWith('/')) {
      return Uri.base.resolve(_apiBaseOverride).toString();
    }
    return _apiBaseOverride;
  }
  // Android 에뮬레이터 안의 localhost는 에뮬레이터 자신 → PC는 10.0.2.2
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:3000';
  }
  return 'http://localhost:3000';
}

/// 공개 데모(읽기 전용 서버)에서 사용자 테스트를 할 때만 켠다.
///   --dart-define=DEMO_WRITE=local → 등록·수정을 서버로 보내지 않고 이 브라우저 메모리에만 둔다.
const localWrites = String.fromEnvironment('DEMO_WRITE') == 'local';

const rateApiBase = 'https://open.er-api.com/v6/latest';

/// loading(=slow) · error · empty · rate-error — 그 외 값이면 평소처럼 요청한다.
const demoState = String.fromEnvironment('DEMO_STATE');

/// 화면에 그대로 보여 줄 수 있는 오류 문장
class ApiException implements Exception {
  const ApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// 화면과 상태 저장소(PlannerStore)가 쓰는 요청 묶음. 테스트에서는 가짜로 바꾼다.
abstract class PlannerApi {
  const PlannerApi();

  Future<List<OutlookSnapshot>> fetchOutlook();
  Future<List<PlannedPayment>> fetchPlannedPayments();
  Future<DemoAssumptions> fetchAssumptions();
  Future<PlannedPayment> createPlannedPayment(PaymentDraft draft);
  Future<PlannedPayment> updatePlannedPayment(int id, PaymentDraft draft);
  Future<ReferenceRates> fetchReferenceRates(String base);
}

class HttpPlannerApi extends PlannerApi {
  const HttpPlannerApi({this.client});

  /// 테스트용. null이면 package:http 기본 함수를 쓴다.
  final http.Client? client;

  Future<http.Response> _get(Uri uri) => client?.get(uri) ?? http.get(uri);

  Future<Object?> _getJson(String path) async {
    switch (demoState) {
      case 'loading' || 'slow':
        await Future<void>.delayed(const Duration(seconds: 3));
      case 'error':
        throw const ApiException('일시적으로 자료를 불러오지 못했습니다. 연결을 확인한 뒤 다시 시도해 주세요.');
    }
    final url = '$apiBase/$path';
    final http.Response res;
    try {
      res = await _get(Uri.parse(url)).timeout(const Duration(seconds: 5));
    } on Exception catch (e) {
      debugPrint('[GET 실패] $url — $e');
      throw const ApiException(
        '서버에 연결하지 못했습니다. 목업 서버가 켜져 있는지, 같은 Wi-Fi인지 확인한 뒤 다시 시도해 주세요.',
      );
    }
    if (res.statusCode != 200) {
      debugPrint('[GET 응답 오류] HTTP ${res.statusCode} $url');
      throw ApiException(
        '자료를 불러오는 중 문제가 생겼습니다(HTTP ${res.statusCode}). 잠시 후 다시 시도해 주세요.',
      );
    }
    return _decode(res, url);
  }

  Future<List<Object?>> _getList(String path) async {
    if (demoState == 'empty') return const [];
    final decoded = await _getJson(path);
    if (decoded is! List) {
      debugPrint('[GET 형식 오류] $path 응답이 배열이 아닙니다.');
      throw const ApiException('자료를 표시하지 못했습니다. 잠시 후 다시 시도해 주세요.');
    }
    return decoded;
  }

  @override
  Future<List<OutlookSnapshot>> fetchOutlook() async {
    final list = await _getList('outlook');
    return list.map(OutlookSnapshot.fromJson).nonNulls.toList();
  }

  @override
  Future<List<PlannedPayment>> fetchPlannedPayments() async {
    final list = await _getList('plannedPayments');
    return list.map(PlannedPayment.fromJson).nonNulls.toList();
  }

  @override
  Future<DemoAssumptions> fetchAssumptions() async {
    if (demoState == 'empty') return DemoAssumptions.fallback;
    final decoded = await _getJson('demoAssumptions');
    return DemoAssumptions.fromJson(decoded) ?? DemoAssumptions.fallback;
  }

  @override
  Future<PlannedPayment> createPlannedPayment(PaymentDraft draft) =>
      _write('POST', 'plannedPayments', draft);

  @override
  Future<PlannedPayment> updatePlannedPayment(
    int id,
    PaymentDraft draft,
  ) async {
    final saved = await _write('PATCH', 'plannedPayments/$id', draft);
    // 다른 항목이 돌아오면 목록의 엉뚱한 줄을 바꾸게 되므로 받지 않는다.
    if (saved.id != id) {
      throw const ApiException('수정 결과가 요청한 항목과 다릅니다. 목록을 새로 불러와 확인해 주세요.');
    }
    return saved;
  }

  /// POST·PATCH 공통: 시간 제한, 읽기 전용(403), 응답 확인을 한곳에서 처리한다.
  Future<PlannedPayment> _write(
    String method,
    String path,
    PaymentDraft draft,
  ) async {
    final url = '$apiBase/$path';
    final http.Response res;
    try {
      final uri = Uri.parse(url);
      final headers = {'Content-Type': 'application/json; charset=utf-8'};
      final body = jsonEncode(draft.toJson());
      final Future<http.Response> request = method == 'PATCH'
          ? (client?.patch(uri, headers: headers, body: body) ??
                http.patch(uri, headers: headers, body: body))
          : (client?.post(uri, headers: headers, body: body) ??
                http.post(uri, headers: headers, body: body));
      res = await request.timeout(const Duration(seconds: 5));
    } on Exception catch (e) {
      debugPrint('[$method 실패] $url — $e');
      // 시간 초과는 서버가 이미 저장했을 수도 있어서, 다시 저장 전에 목록부터 확인하게 한다.
      throw const ApiException(
        '저장 결과를 확인하지 못했습니다. 목록을 새로 불러와 반영됐는지 확인한 뒤 다시 저장해 주세요. 입력한 내용은 그대로 있어요.',
      );
    }
    if (res.statusCode == 403) {
      throw const ApiException(
        '이 서버는 읽기 전용이라 저장할 수 없습니다. 로컬 목업 서버(npm start)로 실행해 주세요.',
      );
    }
    if (res.statusCode == 404) {
      throw const ApiException('수정할 항목을 서버에서 찾지 못했습니다. 목록을 새로 불러와 주세요.');
    }
    if (res.statusCode != 201 && res.statusCode != 200) {
      debugPrint('[$method 응답 오류] HTTP ${res.statusCode} $url');
      throw ApiException('저장하지 못했습니다(HTTP ${res.statusCode}). 다시 시도해 주세요.');
    }
    final saved = PlannedPayment.fromJson(_decode(res, url));
    if (saved == null) {
      throw const ApiException('저장 결과를 확인하지 못했습니다. 목록을 새로 불러와 확인해 주세요.');
    }
    return saved;
  }

  @override
  Future<ReferenceRates> fetchReferenceRates(String base) async {
    if (demoState == 'rate-error') {
      throw const ApiException('참고 환율을 받지 못했습니다.');
    }
    final url = '$rateApiBase/$base';
    final http.Response res;
    try {
      res = await _get(Uri.parse(url)).timeout(const Duration(seconds: 6));
    } on Exception catch (e) {
      debugPrint('[환율 실패] $url — $e');
      throw const ApiException('참고 환율을 받지 못했습니다. 인터넷 연결을 확인해 주세요.');
    }
    if (res.statusCode != 200) {
      throw ApiException('참고 환율을 받지 못했습니다(HTTP ${res.statusCode}).');
    }
    final rates = ReferenceRates.fromJson(_decode(res, url));
    if (rates == null) {
      throw const ApiException('참고 환율 응답을 읽지 못했습니다.');
    }
    return rates;
  }

  Object? _decode(http.Response res, String url) {
    try {
      // 한글이 깨지지 않도록 bytes를 UTF-8로 직접 디코딩
      return jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException catch (e) {
      debugPrint('[JSON 오류] $url — $e');
      throw const ApiException('자료를 표시하지 못했습니다. 잠시 후 다시 시도해 주세요.');
    }
  }
}

/// 읽기는 서버에서, 쓰기는 메모리에서 처리하는 연습용 API. 새로고침하면 처음 자료로 돌아간다.
class LocalWritePlannerApi extends HttpPlannerApi {
  LocalWritePlannerApi({super.client});

  final _written = <int, PlannedPayment>{};
  final _known = <int>{};

  @override
  Future<List<PlannedPayment>> fetchPlannedPayments() async {
    final server = await super.fetchPlannedPayments();
    _known.addAll(server.map((p) => p.id));
    return [
      for (final p in server) _written[p.id] ?? p,
      for (final p in _written.values)
        if (!server.any((s) => s.id == p.id)) p,
    ];
  }

  @override
  Future<PlannedPayment> createPlannedPayment(PaymentDraft draft) async {
    final ids = {..._known, ..._written.keys};
    final id = ids.fold<int>(0, (max, i) => i > max ? i : max) + 1;
    return _keep(id, draft);
  }

  @override
  Future<PlannedPayment> updatePlannedPayment(
    int id,
    PaymentDraft draft,
  ) async {
    if (!_known.contains(id) && !_written.containsKey(id)) {
      throw const ApiException('수정할 항목을 찾지 못했습니다. 목록을 새로 불러와 주세요.');
    }
    return _keep(id, draft);
  }

  PlannedPayment _keep(int id, PaymentDraft draft) {
    final saved = PlannedPayment.fromJson({...draft.toJson(), 'id': id});
    if (saved == null) throw const ApiException('입력한 값을 확인해 주세요.');
    return _written[id] = saved;
  }
}
