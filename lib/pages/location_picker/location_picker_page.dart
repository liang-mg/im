import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:openim_common/openim_common.dart';

/// 位置消息的返回值
class LocationPoint {
  const LocationPoint({
    required this.latitude,
    required this.longitude,
    required this.title,
    required this.address,
  });

  final double latitude;
  final double longitude;
  final String title;
  final String address;

  /// 写入消息体的描述：「标题\n地址」
  String get description => address.isEmpty ? title : '$title\n$address';
}

/// 地图选点页：拖动地图，屏幕中央的大头针即选中的位置
class LocationPickerPage extends StatefulWidget {
  const LocationPickerPage({
    super.key,
    this.initLatitude,
    this.initLongitude,
  });

  final double? initLatitude;
  final double? initLongitude;

  @override
  State<LocationPickerPage> createState() => _LocationPickerPageState();
}

class _LocationPickerPageState extends State<LocationPickerPage> {
  static const _defaultLat = 21.270702; // 湛江
  static const _defaultLng = 110.359115;

  final _mapController = MapController();
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();

  Timer? _debounce;
  late LatLng _center;
  double _zoom = 16;
  bool _mapReady = false;
  bool _loading = false;
  int _requestToken = 0;

  List<PoiItem> _items = [];
  PoiItem? _selected;

  static const _green = Color(0xFF07C160);

  @override
  void initState() {
    super.initState();
    _center = LatLng(
      widget.initLatitude ?? _defaultLat,
      widget.initLongitude ?? _defaultLng,
    );
    _searchCtrl.addListener(_onSearchTextChanged);
    _searchFocus.addListener(_onSearchTextChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAround());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.removeListener(_onSearchTextChanged);
    _searchFocus.removeListener(_onSearchTextChanged);
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearchTextChanged() {
    if (mounted) setState(() {});
  }

  double get _panelHeight {
    final h = MediaQuery.of(context).size.height;
    return (h * 0.42).clamp(260.0, 380.0);
  }

  // ---------------- 数据 ----------------

  void _scheduleRefresh() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _loadAround);
  }

  /// 以地图中心点为准，取「当前选中地点 + 附近地点」
  Future<void> _loadAround() async {
    final token = ++_requestToken;
    if (mounted) setState(() => _loading = true);

    final center = _center;
    PoiItem? current;
    List<PoiItem> nearby = [];
    try {
      current = await LocationService.reverse(center.latitude, center.longitude);
    } catch (_) {}
    if (token != _requestToken) return;
    try {
      nearby =
          await LocationService.nearby(center.latitude, center.longitude);
    } catch (_) {}
    if (token != _requestToken || !mounted) return;

    current ??= PoiItem(
      title: '选定位置',
      address: '${center.latitude.toStringAsFixed(5)}, ${center.longitude.toStringAsFixed(5)}',
      latitude: center.latitude,
      longitude: center.longitude,
    );

    final items = <PoiItem>[current];
    for (final e in nearby) {
      if (e.title != current.title) items.add(e);
    }
    setState(() {
      _items = items;
      _selected = current;
      _loading = false;
    });
  }

  Future<void> _onSubmitSearch(String value) async {
    final keyword = value.trim();
    if (keyword.isEmpty) {
      _loadAround();
      return;
    }
    _searchFocus.unfocus();
    setState(() => _loading = true);
    final token = ++_requestToken;
    List<PoiItem> items = [];
    try {
      items = await LocationService.search(keyword);
    } catch (_) {}
    if (token != _requestToken || !mounted) return;
    if (items.isEmpty) {
      setState(() => _loading = false);
      IMViews.showToast('未找到相关地点');
      return;
    }
    setState(() {
      _items = items;
      _selected = null;
      _loading = false;
    });
  }

  void _onSelect(PoiItem item) {
    _searchFocus.unfocus();
    setState(() => _selected = item);
    _center = LatLng(item.latitude, item.longitude);
    if (_mapReady) _mapController.move(_center, _zoom);
  }

  void _locateMe() {
    Permissions.location(() async {
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 10),
          ),
        );
        final gcj = LocationService.gcjFromWgs(pos.latitude, pos.longitude);
        _center = LatLng(gcj.$1, gcj.$2);
        if (_mapReady) _mapController.move(_center, 16);
        setState(() => _zoom = 16);
        _loadAround();
      } catch (e) {
        IMViews.showToast('定位失败，请检查定位服务是否开启');
      }
    });
  }

  void _confirm() {
    final point = _selected ??
        PoiItem(
          title: '选定位置',
          address: '',
          latitude: _center.latitude,
          longitude: _center.longitude,
        );
    Get.back(
      result: LocationPoint(
        latitude: point.latitude,
        longitude: point.longitude,
        title: point.title,
        address: point.address,
      ),
    );
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    final panelHeight = _panelHeight;
    return Scaffold(
      backgroundColor: Styles.c_F0F2F6,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(child: _buildMap()),
                // 居中大头针（针尖对准地图中心）
                Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: Transform.translate(
                        offset: Offset(0, -22.h),
                        child: _pin(size: 40.w),
                      ),
                    ),
                  ),
                ),
                // 顶部 取消 / 发送
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(14.w, 8.h, 14.w, 0),
                      child: Row(
                        children: [
                          _buildCancelBtn(),
                          const Spacer(),
                          _buildSendBtn(),
                        ],
                      ),
                    ),
                  ),
                ),
                // 左下：回到我的位置 + 比例尺
                Positioned(
                  left: 12.w,
                  bottom: 14.h,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLocateBtn(),
                      8.verticalSpace,
                      if (_loading)
                        SizedBox(
                          width: 16.w,
                          height: 16.w,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(_green),
                          ),
                        ),
                    ],
                  ),
                ),
                // 右下：地图标识
                Positioned(
                  right: 10.w,
                  bottom: 8.h,
                  child: '腾讯地图'.toText
                    ..style = TextStyle(
                      fontSize: 10.sp,
                      color: Colors.black.withOpacity(.45),
                      shadows: const [
                        Shadow(color: Colors.white, blurRadius: 2),
                      ],
                    ),
                ),
              ],
            ),
          ),
          _buildPanel(panelHeight),
        ],
      ),
    );
  }

  Widget _buildMap() {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: _center,
        initialZoom: _zoom,
        minZoom: 3,
        maxZoom: 18,
        onMapReady: () => _mapReady = true,
        onPositionChanged: (camera, hasGesture) {
          _center = camera.center;
          if ((camera.zoom - _zoom).abs() > 0.01) {
            setState(() => _zoom = camera.zoom);
          }
          if (hasGesture) _scheduleRefresh();
        },
      ),
      children: [
        TileLayer(
          urlTemplate:
              'https://webrd0{s}.is.autonavi.com/appmaptile?lang=zh_cn&size=1&scale=1&style=8&x={x}&y={y}&z={z}',
          subdomains: const ['1', '2', '3', '4'],
          userAgentPackageName: 'com.openim.app',
          maxZoom: 18,
          retinaMode: false,
        ),
      ],
    );
  }

  Widget _pin({required double size}) {
    return SizedBox(
      width: size,
      height: size * 1.15,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Icon(
            Icons.place,
            size: size,
            color: _green,
            shadows: [
              Shadow(
                color: Colors.black.withOpacity(.35),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          Positioned(
            top: size * 0.28,
            child: Container(
              width: size * 0.28,
              height: size * 0.28,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCancelBtn() {
    return GestureDetector(
      onTap: () => Get.back(),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
        child: StrRes.cancel.toText
          ..style = TextStyle(
            fontSize: 16.sp,
            color: Colors.white,
            shadows: [
              Shadow(
                color: Colors.black.withOpacity(.45),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
      ),
    );
  }

  Widget _buildSendBtn() {
    return GestureDetector(
      onTap: _confirm,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: _green,
          borderRadius: BorderRadius.circular(6.r),
          boxShadow: [
            BoxShadow(
              color: _green.withOpacity(.35),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: StrRes.send.toText..style = Styles.ts_FFFFFF_14sp_medium,
      ),
    );
  }

  Widget _buildLocateBtn() {
    return GestureDetector(
      onTap: _locateMe,
      child: Container(
        width: 40.w,
        height: 40.w,
        decoration: BoxDecoration(
          color: Styles.c_FFFFFF,
          borderRadius: BorderRadius.circular(6.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(.12),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          Icons.gps_fixed,
          size: 20.w,
          color: const Color(0xFF0089FF),
        ),
      ),
    );
  }

  Widget _buildPanel(double panelHeight) {
    return Container(
      height: panelHeight,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Styles.c_FFFFFF,
        borderRadius: BorderRadius.vertical(top: Radius.circular(14.r)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(.08),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(12.w, 12.h, 12.w, 8.h),
              child: _buildSearchBox(),
            ),
            Expanded(child: _buildList()),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBox() {
    final hasText = _searchCtrl.text.isNotEmpty;
    final showPlaceholder = !hasText && !_searchFocus.hasFocus;
    return Container(
      height: 38.h,
      padding: EdgeInsets.symmetric(horizontal: 10.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F3F5),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Row(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                TextField(
                  controller: _searchCtrl,
                  focusNode: _searchFocus,
                  textAlign: TextAlign.center,
                  textInputAction: TextInputAction.search,
                  onSubmitted: _onSubmitSearch,
                  style: Styles.ts_0C1C33_14sp,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                if (showPlaceholder)
                  IgnorePointer(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.search,
                          size: 17.w,
                          color: const Color(0xFF9AA0A6),
                        ),
                        4.horizontalSpace,
                        '搜索地点'.toText..style = Styles.ts_8E9AB0_14sp,
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (hasText)
            GestureDetector(
              onTap: () {
                _searchCtrl.clear();
                _searchFocus.unfocus();
                _loadAround();
              },
              child: Icon(
                Icons.cancel,
                size: 16.w,
                color: const Color(0xFFC8CDD4),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildList() {
    if (_items.isEmpty) {
      return Center(
        child: (_loading ? '正在获取地点...' : '暂无地点数据')
            .toText
          ..style = Styles.ts_8E9AB0_14sp,
      );
    }
    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: _items.length,
      separatorBuilder: (_, __) => Divider(
        height: 1,
        thickness: .5,
        indent: 16.w,
        endIndent: 16.w,
        color: const Color(0xFFEDEFF2),
      ),
      itemBuilder: (_, index) {
        final item = _items[index];
        return _buildItem(item, identical(item, _selected));
      },
    );
  }

  Widget _buildItem(PoiItem item, bool selected) {
    final subtitle = item.distance > 0
        ? '${_distanceText(item.distance)} | ${item.address}'
        : item.address;
    return InkWell(
      onTap: () => _onSelect(item),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  item.title.toText
                    ..style = TextStyle(
                      fontSize: 16.sp,
                      color: Styles.c_0C1C33,
                      fontWeight: FontWeight.w500,
                    )
                    ..maxLines = 1
                    ..overflow = TextOverflow.ellipsis,
                  if (subtitle.isNotEmpty) ...[
                    4.verticalSpace,
                    subtitle.toText
                      ..style = Styles.ts_8E9AB0_12sp
                      ..maxLines = 1
                      ..overflow = TextOverflow.ellipsis,
                  ],
                ],
              ),
            ),
            if (selected)
              Padding(
                padding: EdgeInsets.only(left: 8.w),
                child: Icon(Icons.check, size: 20.w, color: _green),
              ),
          ],
        ),
      ),
    );
  }

  String _distanceText(double meters) {
    if (meters < 1000) return '${meters.round()}米内';
    return '${(meters / 1000).toStringAsFixed(1)}km内';
  }
}
