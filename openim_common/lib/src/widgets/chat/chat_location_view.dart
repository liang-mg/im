import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:latlong2/latlong.dart';
import 'package:openim_common/openim_common.dart';

/// 位置消息卡片：标题 + 地址 + 地图缩略图（点击由 ChatItemView 统一分发到地图页）
class ChatLocationView extends StatelessWidget {
  const ChatLocationView({
    Key? key,
    required this.isISend,
    required this.message,
    this.onTap,
  }) : super(key: key);

  final bool isISend;
  final Message message;
  final Function()? onTap;

  double get _latitude => message.locationElem?.latitude ?? 0;

  double get _longitude => message.locationElem?.longitude ?? 0;

  bool get _hasCoordinate => _latitude != 0 || _longitude != 0;

  @override
  Widget build(BuildContext context) {
    final desc = IMUtils.parseLocationDescription(
      message.locationElem?.description,
    );
    final title = desc.$1.isEmpty ? StrRes.location : desc.$1;
    final address = desc.$2;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 240.w,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Styles.c_FFFFFF,
          borderRadius: BorderRadius.circular(6.r),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            10.verticalSpace,
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 10.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  title.toText
                    ..style = TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                      color: Styles.c_0C1C33,
                      height: 1.3,
                    )
                    ..maxLines = 2
                    ..overflow = TextOverflow.ellipsis,
                  if (address.isNotEmpty) ...[
                    4.verticalSpace,
                    address.toText
                      ..style = Styles.ts_8E9AB0_12sp
                      ..maxLines = 1
                      ..overflow = TextOverflow.ellipsis,
                  ],
                ],
              ),
            ),
            8.verticalSpace,
            SizedBox(
              height: 96.h,
              width: double.infinity,
              child: _hasCoordinate
                  ? Stack(
                      children: [
                        Positioned.fill(
                          child: FlutterMap(
                            options: MapOptions(
                              initialCenter: LatLng(_latitude, _longitude),
                              initialZoom: 16,
                              interactionOptions: const InteractionOptions(
                                flags: InteractiveFlag.none,
                              ),
                            ),
                            children: [
                              TileLayer(
                                urlTemplate:
                                    'https://webrd0{s}.is.autonavi.com/appmaptile?lang=zh_cn&size=1&scale=1&style=8&x={x}&y={y}&z={z}',
                                subdomains: const ['1', '2', '3', '4'],
                                userAgentPackageName: 'com.openim.app',
                                maxZoom: 18,
                              ),
                            ],
                          ),
                        ),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: Center(
                              child: Transform.translate(
                                offset: Offset(0, -11.h),
                                child: _pin(),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 6.w,
                          bottom: 3.h,
                          child: '腾讯地图'.toText
                            ..style = TextStyle(
                              fontSize: 9.sp,
                              color: Colors.black.withOpacity(.45),
                              shadows: const [
                                Shadow(color: Colors.white, blurRadius: 2),
                              ],
                            ),
                        ),
                      ],
                    )
                  : Container(
                      color: Styles.c_F0F2F6,
                      alignment: Alignment.center,
                      child: ImageRes.toolboxLocation.toImage
                        ..width = 24.w
                        ..height = 24.h,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// 绿色定位大头针，针尖对准地图中心
  Widget _pin() {
    final size = 22.w;
    return SizedBox(
      width: size,
      height: size * 1.15,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Icon(
            Icons.place,
            size: size,
            color: const Color(0xFF07C160),
            shadows: [
              Shadow(
                color: Colors.black.withOpacity(.3),
                blurRadius: 4,
                offset: const Offset(0, 1),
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
}
