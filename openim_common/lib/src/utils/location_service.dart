import 'dart:math' as math;

import 'package:dio/dio.dart';

/// 地点条目
/// 说明：坐标统一按 GCJ-02（火星坐标）保存，可直接用于高德/腾讯底图，
/// 也可直接交给高德/腾讯/百度地图 App 打开。
class PoiItem {
  const PoiItem({
    required this.title,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.distance = 0,
  });

  final String title;
  final String address;
  final double latitude;
  final double longitude;

  /// 与地图中心点的距离（米），选中项为 0
  final double distance;

  PoiItem copyWith({double? distance}) => PoiItem(
        title: title,
        address: address,
        latitude: latitude,
        longitude: longitude,
        distance: distance ?? this.distance,
      );

  String get coordText =>
      '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';
}

/// 地图选点用到的地点服务
/// 逆向解析 / 关键字搜索走 OSM Nominatim，附近地点走 Overpass，
/// 都不需要申请 Key；任何一步失败都只返回空结果，不阻断选点流程。
class LocationService {
  LocationService._();

  static const _nominatim = 'https://nominatim.openstreetmap.org';
  static const _overpass = 'https://overpass-api.de/api/interpreter';

  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 10),
      headers: const {
        'User-Agent': 'OpenIMFlutterDemo/1.0',
        'Accept': 'application/json',
      },
    ),
  );

  /// 逆地理：把地图中心点解析成「地点名 + 地址」
  /// [latitude] / [longitude] 传 GCJ-02
  static Future<PoiItem?> reverse(double latitude, double longitude) async {
    final wgs = gcjToWgs(latitude, longitude);
    final resp = await _dio.get(
      '$_nominatim/reverse',
      queryParameters: {
        'format': 'jsonv2',
        'lat': wgs.$1,
        'lon': wgs.$2,
        'zoom': 18,
        'addressdetails': 1,
        'accept-language': 'zh-CN,zh',
      },
    );
    final data = resp.data;
    if (data is! Map) return null;
    final name = '${data['name'] ?? ''}'.trim();
    final display = '${data['display_name'] ?? ''}'.trim();
    final addr = data['address'] is Map ? data['address'] as Map : const {};
    final title = name.isNotEmpty
        ? name
        : '${addr['road'] ?? addr['neighbourhood'] ?? addr['suburb'] ?? addr['city'] ?? ''}'
            .trim();
    if (title.isEmpty && display.isEmpty) return null;
    return PoiItem(
      title: title.isEmpty ? _firstPart(display) : title,
      address: _formatAddress(display),
      latitude: latitude,
      longitude: longitude,
    );
  }

  /// 关键字搜索地点
  static Future<List<PoiItem>> search(String keyword) async {
    final resp = await _dio.get(
      '$_nominatim/search',
      queryParameters: {
        'format': 'jsonv2',
        'q': keyword,
        'limit': 15,
        'addressdetails': 1,
        'accept-language': 'zh-CN,zh',
      },
    );
    final data = resp.data;
    if (data is! List) return [];
    final items = <PoiItem>[];
    for (final e in data) {
      if (e is! Map) continue;
      final wLat = double.tryParse('${e['lat']}');
      final wLng = double.tryParse('${e['lon']}');
      if (wLat == null || wLng == null) continue;
      final gcj = gcjFromWgs(wLat, wLng);
      final name = '${e['name'] ?? ''}'.trim();
      final display = '${e['display_name'] ?? ''}'.trim();
      items.add(
        PoiItem(
          title: name.isEmpty ? _firstPart(display) : name,
          address: _formatAddress(display),
          latitude: gcj.$1,
          longitude: gcj.$2,
        ),
      );
    }
    return items;
  }

  /// 地图中心点附近的 POI（带名字的节点）
  static Future<List<PoiItem>> nearby(
    double latitude,
    double longitude, {
    int radius = 500,
  }) async {
    final wgs = gcjToWgs(latitude, longitude);
    final query =
        '[out:json][timeout:8];node(around:$radius,${wgs.$1},${wgs.$2})["name"];out 40;';
    final resp = await _dio.post(
      _overpass,
      data: 'data=${Uri.encodeComponent(query)}',
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        receiveTimeout: const Duration(seconds: 10),
      ),
    );
    final data = resp.data;
    if (data is! Map) return [];
    final elements = data['elements'];
    if (elements is! List) return [];

    final items = <PoiItem>[];
    final seen = <String>{};
    for (final e in elements) {
      if (e is! Map) continue;
      final tags = e['tags'];
      if (tags is! Map) continue;
      final name = '${tags['name'] ?? ''}'.trim();
      if (name.isEmpty || !seen.add(name)) continue;
      final wLat = (e['lat'] as num?)?.toDouble();
      final wLng = (e['lon'] as num?)?.toDouble();
      if (wLat == null || wLng == null) continue;
      final gcj = gcjFromWgs(wLat, wLng);
      items.add(
        PoiItem(
          title: name,
          address: '${tags['addr:street'] ?? tags['addr:city'] ?? ''}'.trim(),
          latitude: gcj.$1,
          longitude: gcj.$2,
          distance: distanceBetween(latitude, longitude, gcj.$1, gcj.$2),
        ),
      );
    }
    items.sort((a, b) => a.distance.compareTo(b.distance));
    return items.take(12).toList();
  }

  /// 两点间距离（米）
  static double distanceBetween(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const earthRadius = 6378137.0;
    final dLat = _rad(lat2 - lat1);
    final dLng = _rad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat1)) *
            math.cos(_rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static String _firstPart(String display) {
    final parts = _split(display);
    return parts.isEmpty ? '' : parts.first;
  }

  static List<String> _split(String display) => display
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty && e != '中国' && e != 'China')
      .toList();

  static String _formatAddress(String display) {
    final parts = _split(display);
    if (parts.length > 4) parts.removeRange(4, parts.length);
    return parts.join(' ');
  }

  static double _rad(double d) => d * math.pi / 180.0;

  // ---------------- GCJ-02 / WGS-84 互转 ----------------

  static const double _a = 6378245.0;
  static const double _ee = 0.00669342162296594323;

  static bool _outOfChina(double lat, double lng) =>
      lng < 72.004 || lng > 137.8347 || lat < 0.8293 || lat > 55.8271;

  static double _transformLat(double x, double y) {
    var ret = -100.0 +
        2.0 * x +
        3.0 * y +
        0.2 * y * y +
        0.1 * x * y +
        0.2 * math.sqrt(x.abs());
    ret += (20.0 * math.sin(6.0 * x * math.pi) +
            20.0 * math.sin(2.0 * x * math.pi)) *
        2.0 /
        3.0;
    ret += (20.0 * math.sin(y * math.pi) +
            40.0 * math.sin(y / 3.0 * math.pi)) *
        2.0 /
        3.0;
    ret += (160.0 * math.sin(y / 12.0 * math.pi) +
            320 * math.sin(y * math.pi / 30.0)) *
        2.0 /
        3.0;
    return ret;
  }

  static double _transformLng(double x, double y) {
    var ret = 300.0 +
        x +
        2.0 * y +
        0.1 * x * x +
        0.1 * x * y +
        0.1 * math.sqrt(x.abs());
    ret += (20.0 * math.sin(6.0 * x * math.pi) +
            20.0 * math.sin(2.0 * x * math.pi)) *
        2.0 /
        3.0;
    ret += (20.0 * math.sin(x * math.pi) +
            40.0 * math.sin(x / 3.0 * math.pi)) *
        2.0 /
        3.0;
    ret += (150.0 * math.sin(x / 12.0 * math.pi) +
            300.0 * math.sin(x / 30.0 * math.pi)) *
        2.0 /
        3.0;
    return ret;
  }

  /// WGS-84 -> GCJ-02
  static (double, double) gcjFromWgs(double lat, double lng) {
    if (_outOfChina(lat, lng)) return (lat, lng);
    final dLat = _transformLat(lng - 105.0, lat - 35.0);
    final dLng = _transformLng(lng - 105.0, lat - 35.0);
    final radLat = lat / 180.0 * math.pi;
    var magic = math.sin(radLat);
    magic = 1 - _ee * magic * magic;
    final sqrtMagic = math.sqrt(magic);
    final mgLat =
        lat + (dLat * 180.0) / ((_a * (1 - _ee)) / (magic * sqrtMagic) * math.pi);
    final mgLng =
        lng + (dLng * 180.0) / (_a / sqrtMagic * math.cos(radLat) * math.pi);
    return (mgLat, mgLng);
  }

  /// GCJ-02 -> WGS-84（粗略反解，误差在米级内）
  static (double, double) gcjToWgs(double lat, double lng) {
    final gcj = gcjFromWgs(lat, lng);
    return (lat * 2 - gcj.$1, lng * 2 - gcj.$2);
  }
}
