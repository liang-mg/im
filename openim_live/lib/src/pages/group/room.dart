import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:openim_common/openim_common.dart' hide Participant;

import '../../live_client.dart';
import '../../widgets/live_button.dart';
import '../single/widgets/call_state.dart';
import '../single/widgets/participant.dart';

/// 群聊语音/视频通话（多人）
class GroupRoomView extends SignalView {
  const GroupRoomView({
    super.key,
    required super.callType,
    required super.initState,
    required super.userID,
    required super.callEventSubject,
    required super.autoPickup,
    super.roomID,
    super.onClose,
    super.onBindRoomID,
    super.onBusyLine,
    super.onDial,
    super.onStartCalling,
    super.onTapCancel,
    super.onTapHangup,
    super.onTapPickup,
    super.onTapReject,
    super.onWaitingAccept,
    super.onSyncUserInfo,
    super.onError,
    super.onRoomDisconnected,
    this.groupID,
  });

  final String? groupID;

  @override
  SignalState<GroupRoomView> createState() => _GroupRoomViewState();
}

class _GroupRoomViewState extends SignalState<GroupRoomView> {
  static const _green = Color(0xFF07C160);

  Room? _room;
  EventsListener<RoomEvent>? _listener;
  StreamSubscription? _stateSub;

  Timer? _timer;
  int _seconds = 0;

  String? _groupName;
  String? _groupFaceURL;
  final _members = <String, GroupMembersInfo>{};

  bool _hadRemote = false;
  bool _leaving = false;

  /// 群视频主画面选中的参与者 identity（点击底部小窗切换）
  String? _mainUserID;

  bool get _isVideo => widget.callType == CallType.video;

  @override
  void initState() {
    super.initState();
    // 群通话：单个成员的接听/拒绝/超时不影响整通电话，接管父类的状态监听
    callEventSub?.cancel();
    callEventSub = sameRoomSignalStream.listen(_onGroupStateUpdate);
    _stateSub = callStateSubject.stream.listen((state) {
      if (!mounted) return;
      setState(() => callState = state);
    });
    _loadGroup();
  }

  void _onGroupStateUpdate(CallEvent event) {
    Logger.print('group call event: ${event.state}');
    if (!mounted) return;
    if (event.state == CallState.call ||
        event.state == CallState.beCalled ||
        event.state == CallState.connecting ||
        event.state == CallState.calling) {
      callStateSubject.add(event.state);
    }

    switch (event.state) {
      case CallState.beCanceled:
        // 发起人在接通前取消了
        widget.onClose?.call();
        break;
      case CallState.otherReject:
        IMViews.showToast('${StrRes.rejectCall}');
        break;
      default:
        break;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _stateSub?.cancel();
    (() async {
      _room?.removeListener(_onRoomChanged);
      await _listener?.dispose();
      for (final p in _room?.remoteParticipants.values ?? <RemoteParticipant>[]) {
        await p.dispose();
      }
      await _room?.localParticipant?.dispose();
      await _room?.disconnect();
      await _room?.dispose();
    })();
    super.dispose();
  }

  Future<void> _loadGroup() async {
    final gid = widget.groupID;
    if (gid == null) return;
    try {
      final infos = await OpenIM.iMManager.groupManager.getGroupsInfo(groupIDList: [gid]);
      final info = infos.firstOrNull;
      if (null != info && mounted) {
        setState(() {
          _groupName = info.groupName;
          _groupFaceURL = info.faceURL;
        });
      }
    } catch (_) {}
    try {
      final list = await OpenIM.iMManager.groupManager.getGroupMemberList(
        groupID: gid,
        count: 500,
      );
      for (final e in list) {
        if (null != e.userID) _members[e.userID!] = e;
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  @override
  Future<void> connect() async {
    final url = certificate.liveURL!;
    final token = certificate.token!;
    final busyLineUsers = certificate.busyLineUserIDList ?? [];
    if (busyLineUsers.isNotEmpty) {
      widget.onBusyLine?.call();
      widget.onClose?.call();
      return;
    }
    try {
      _room = Room();
      _listener = _room!.createListener();
      await _room!.connect(
        url,
        token,
        roomOptions: RoomOptions(
          dynacast: true,
          adaptiveStream: true,
          defaultCameraCaptureOptions: const CameraCaptureOptions(
            params: VideoParametersPresets.h720_169,
          ),
        ),
      );
      if (!mounted) return;
      _room!.addListener(_onRoomChanged);
      _listener!
        ..on<ActiveSpeakersChangedEvent>((_) => _refresh())
        ..on<ParticipantConnectedEvent>((_) => _refresh())
        ..on<ParticipantDisconnectedEvent>((_) => _refresh())
        ..on<TrackSubscribedEvent>((_) => _refresh())
        ..on<TrackUnsubscribedEvent>((_) => _refresh())
        ..on<LocalTrackPublishedEvent>((_) => _refresh())
        ..on<LocalTrackUnpublishedEvent>((_) => _refresh())
        ..on<TrackMutedEvent>((_) => _refresh())
        ..on<TrackUnmutedEvent>((_) => _refresh())
        ..on<RoomDisconnectedEvent>((event) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            widget.onRoomDisconnected?.call();
            widget.onClose?.call();
          });
        });
      await _publish();
      _startTimer();
      if (callState == CallState.call || callState == CallState.connecting) {
        widget.onWaitingAccept?.call();
      }
      _refresh();
    } catch (error, stackTrace) {
      widget.onError?.call(error, stackTrace);
    }
  }

  @override
  bool existParticipants() => _room?.remoteParticipants.isNotEmpty == true;

  void _refresh() {
    if (!mounted) return;
    final hasRemote = existParticipants();
    if (hasRemote) _hadRemote = true;
    if (hasRemote && callState != CallState.calling) {
      callStateSubject.add(CallState.calling);
      widget.onStartCalling?.call();
    }
    if (!hasRemote && _hadRemote && !_leaving) {
      // 其他成员都离开了，自己也退出
      _leaving = true;
      _hadRemote = false;
      _timer?.cancel();
      onTapHangup(false);
      return;
    }
    setState(() {});
  }

  void _onRoomChanged() => _refresh();

  void _startTimer() {
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _seconds++);
      duration = _seconds;
    });
  }

  Future<void> _publish() async {
    final lp = _room?.localParticipant;
    if (null == lp) return;
    try {
      await lp.setCameraEnabled(_isVideo);
    } catch (error) {
      Logger.print('group call publish video failed: $error');
    }
    try {
      await lp.setMicrophoneEnabled(enabledMicrophone);
    } catch (error) {
      Logger.print('group call publish audio failed: $error');
    }
  }

  List<ParticipantTrack> _tracks() {
    final room = _room;
    if (null == room) return [];
    final list = <ParticipantTrack>[];
    final lp = room.localParticipant;
    if (null != lp) {
      list.add(ParticipantTrack(participant: lp, videoTrack: _videoTrackOf(lp), isScreenShare: false));
    }
    for (final p in room.remoteParticipants.values) {
      list.add(ParticipantTrack(participant: p, videoTrack: _videoTrackOf(p), isScreenShare: false));
    }
    return list;
  }

  VideoTrack? _videoTrackOf(Participant p) {
    for (final pub in p.videoTrackPublications) {
      if (pub.isScreenShare) continue;
      final track = pub.track;
      if (track is VideoTrack) return track;
    }
    return null;
  }

  // ---------------- 交互 ----------------

  void _toggleMic() async {
    final enabled = !enabledMicrophone;
    enabledMicrophone = enabled;
    onChangedMicStatus(enabled);
    setState(() {});
    try {
      await _room?.localParticipant?.setMicrophoneEnabled(enabled);
    } catch (error) {
      Logger.print('toggle mic failed: $error');
    }
  }

  void _toggleSpeaker() async {
    final enabled = !enabledSpeaker;
    enabledSpeaker = enabled;
    onChangedSpeakerStatus(enabled);
    setState(() {});
    try {
      await Hardware.instance.setSpeakerphoneOn(enabled);
    } catch (error) {
      Logger.print('toggle speaker failed: $error');
    }
  }

  void _toggleCamera() async {
    final lp = _room?.localParticipant;
    if (null == lp) return;
    try {
      await lp.setCameraEnabled(!lp.isCameraEnabled());
      _refresh();
    } catch (error) {
      Logger.print('toggle camera failed: $error');
    }
  }

  /// 通话中邀请更多群成员
  Future<void> _inviteMore() async {
    final gid = widget.groupID;
    if (null == gid) return;
    final inCall = <String>{
      OpenIM.iMManager.userID,
      ...?_room?.remoteParticipants.keys,
    };
    final candidates = _members.values
        .where((e) => null != e.userID && !inCall.contains(e.userID))
        .toList();
    if (candidates.isEmpty) {
      IMViews.showToast('没有可邀请的群成员');
      return;
    }
    final selected = <String>{};
    final result = await _showInviteSheet(
      candidates,
      (ids) {
        selected
          ..clear()
          ..addAll(ids);
      },
    );
    if (null == result || result.isEmpty) return;
    await _sendInvite(result);
  }

  /// 邀请面板用 OverlayEntry 直接插到根 overlay。
  /// 通话页本身就是 OverlayEntry（见 live_client.dart），Get.bottomSheet 走
  /// GetX 自己的 navigator，层级更低，会被通话页盖住——关掉电话才看得到。
  Future<List<String>?> _showInviteSheet(
    List<GroupMembersInfo> candidates,
    ValueChanged<List<String>> onChanged,
  ) {
    final completer = Completer<List<String>?>();
    OverlayEntry? entry;

    void close(List<String>? result) {
      entry?.remove();
      if (!completer.isCompleted) completer.complete(result);
    }

    entry = OverlayEntry(
      builder: (_) => Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => close(null),
                behavior: HitTestBehavior.opaque,
                child: Container(color: Colors.black54),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _InviteMemberSheet(
                members: candidates,
                onChanged: onChanged,
                onClose: close,
              ),
            ),
          ],
        ),
      ),
    );
    Overlay.of(context).insert(entry);
    return completer.future;
  }

  Future<void> _sendInvite(List<String> userIDs) async {
    final roomID = this.roomID;
    if (null == roomID) return;
    final invitation = InvitationInfo(
      inviterUserID: OpenIM.iMManager.userID,
      inviteeUserIDList: [OpenIM.iMManager.userID, ...userIDs],
      roomID: roomID,
      timeout: 30,
      mediaType: _isVideo ? 'video' : 'audio',
      sessionType: 3,
      platformID: IMUtils.getPlatform(),
      groupID: widget.groupID,
    );
    final data = {
      'customType': CustomMessageType.callingInvite,
      'data': invitation.toJson(),
    };
    try {
      for (final uid in userIDs) {
        final message = await OpenIM.iMManager.messageManager.createCustomMessage(
          data: jsonEncode(data),
          extension: '',
          description: '',
        );
        await OpenIM.iMManager.messageManager.sendMessage(
          message: message,
          offlinePushInfo: OfflinePushInfo(),
          userID: uid,
          isOnlineOnly: true,
        );
      }
      IMViews.showToast('邀请已发送');
    } catch (e) {
      IMViews.showToast(e.toString());
    }
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    final tracks = _tracks();
    return Material(
      color: Colors.black,
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              // Flutter 不允许 Container 同时传 color 和 decoration，
              // 视频时把背景色放进 BoxDecoration 里，避免断言崩溃。
              color: _isVideo ? Colors.black : null,
              gradient: _isVideo
                  ? null
                  : const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF23262B), Color(0xFF141619)],
                    ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _header(),
                Expanded(child: _body(tracks)),
                _controls(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 4.h),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: (_groupName ?? StrRes.groupCall).toText
                  ..style = Styles.ts_FFFFFF_17sp_semibold
                  ..maxLines = 1
                  ..overflow = TextOverflow.ellipsis,
              ),
            ],
          ),
          4.verticalSpace,
          _statusText().toText
            ..style = TextStyle(
              fontSize: 13.sp,
              color: Colors.white.withOpacity(.6),
            ),
        ],
      ),
    );
  }

  String _statusText() {
    switch (callState) {
      case CallState.beCalled:
        return _isVideo ? StrRes.invitedVideoCallHint : StrRes.invitedVoiceCallHint;
      case CallState.call:
        return _isVideo ? StrRes.waitingVideoCallHint : StrRes.waitingVoiceCallHint;
      case CallState.connecting:
        return StrRes.connecting;
      default:
        final count = (_room?.remoteParticipants.length ?? 0) + 1;
        return '${IMUtils.seconds2HMS(_seconds)}  ·  $count人';
    }
  }

  Widget _body(List<ParticipantTrack> tracks) {
    if (callState == CallState.beCalled) return _incomingView();
    if (callState == CallState.call || callState == CallState.connecting) {
      return _waitingView();
    }
    return _stageView(tracks);
  }

  Widget _incomingView() {
    final info = _members[widget.userID];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AvatarView(
          width: 76.w,
          height: 76.h,
          url: _groupFaceURL ?? info?.faceURL,
          text: _groupName ?? info?.nickname,
          textStyle: Styles.ts_FFFFFF_17sp,
          isGroup: true,
        ),
        14.verticalSpace,
        (_groupName ?? StrRes.groupCall).toText
          ..style = Styles.ts_FFFFFF_20sp_medium
          ..maxLines = 1,
        10.verticalSpace,
        (_isVideo ? StrRes.invitedVideoCallHint : StrRes.invitedVoiceCallHint).toText
          ..style = TextStyle(fontSize: 15.sp, color: Colors.white.withOpacity(.7)),
      ],
    );
  }

  Widget _waitingView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AvatarView(
          width: 76.w,
          height: 76.h,
          url: _groupFaceURL,
          text: _groupName,
          textStyle: Styles.ts_FFFFFF_17sp,
          isGroup: true,
        ),
        14.verticalSpace,
        (_groupName ?? StrRes.groupCall).toText
          ..style = Styles.ts_FFFFFF_20sp_medium
          ..maxLines = 1,
        10.verticalSpace,
        '正在等待成员加入…'.toText
          ..style = TextStyle(fontSize: 15.sp, color: Colors.white.withOpacity(.7)),
      ],
    );
  }

  /// 大画面 + 底部小窗，点击小窗切换主画面（对齐桌面端群视频效果）
  Widget _stageView(List<ParticipantTrack> tracks) {
    if (tracks.isEmpty) return _waitingView();

    // 选中的成员已离开时回退：优先第一个开视频的远端，否则第一个远端，否则自己
    if (_mainUserID == null ||
        !tracks.any((t) => t.participant.identity == _mainUserID)) {
      bool hasVideo(ParticipantTrack t) =>
          t.videoTrack != null && !t.videoTrack!.muted;
      final firstRemoteVideo = tracks.firstWhereOrNull(
        (t) => t.participant is! LocalParticipant && hasVideo(t),
      );
      final firstRemote = tracks.firstWhereOrNull(
        (t) => t.participant is! LocalParticipant,
      );
      _mainUserID = (firstRemoteVideo ?? firstRemote ?? tracks.first)
          .participant.identity;
    }

    final mainTrack = tracks.firstWhere(
      (t) => t.participant.identity == _mainUserID,
      orElse: () => tracks.first,
    );

    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
            child: _stageTile(mainTrack, isMain: true),
          ),
        ),
        if (tracks.length > 1)
          SizedBox(
            height: 92.h,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 8.w),
              itemCount: tracks.length,
              separatorBuilder: (_, __) => 8.horizontalSpace,
              itemBuilder: (_, index) {
                final t = tracks[index];
                final selected = t.participant.identity == _mainUserID;
                return GestureDetector(
                  onTap: () =>
                      setState(() => _mainUserID = t.participant.identity),
                  child: Container(
                    key: ValueKey(t.participant.identity),
                    width: 72.w,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(
                        color: selected ? _green : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: _stageTile(t, isMain: false),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _stageTile(ParticipantTrack track, {required bool isMain}) {
    final identity = track.participant.identity;
    final info = _members[identity];
    final isLocal = track.participant is LocalParticipant;
    final remoteName = track.participant.name;
    final name = isLocal
        ? (info?.nickname ?? OpenIM.iMManager.userInfo.nickname ?? '我')
        : (info?.nickname ??
            (remoteName.trim().isNotEmpty ? remoteName : identity));
    final speaking = track.participant.isSpeaking;
    final micOn = track.participant.isMicrophoneEnabled();
    final videoOn = track.videoTrack != null && !track.videoTrack!.muted;

    return ClipRRect(
      borderRadius: BorderRadius.circular(isMain ? 12.r : 8.r),
      child: Container(
        color: const Color(0xFF2B3038),
        child: Stack(
          children: [
            Positioned.fill(
              child: (_isVideo && videoOn)
                  ? VideoTrackRenderer(
                      track.videoTrack!,
                      fit: isMain ? VideoViewFit.contain : VideoViewFit.cover,
                    )
                  : Center(
                      child: AvatarView(
                        width: isMain ? 72.w : 40.w,
                        height: isMain ? 72.h : 40.h,
                        url: info?.faceURL,
                        text: name,
                        textStyle: isMain
                            ? Styles.ts_FFFFFF_17sp
                            : Styles.ts_FFFFFF_14sp,
                      ),
                    ),
            ),
            Positioned(
              left: isMain ? 10.w : 4.w,
              right: isMain ? 10.w : 4.w,
              bottom: isMain ? 10.h : 4.h,
              child: Row(
                children: [
                  Icon(
                    micOn ? Icons.mic : Icons.mic_off,
                    size: (isMain ? 15 : 12).w,
                    color: micOn ? Colors.white70 : const Color(0xFFFF7A70),
                  ),
                  (isMain ? 5 : 3).horizontalSpace,
                  Expanded(
                    child: name.toText
                      ..style = TextStyle(
                        fontSize: (isMain ? 13 : 10).sp,
                        color: Colors.white,
                        shadows: const [Shadow(color: Colors.black45, blurRadius: 3)],
                      )
                      ..maxLines = 1
                      ..overflow = TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (isMain && speaking)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: _green, width: 2),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _controls() {
    List<Widget> buttons;
    if (callState == CallState.beCalled) {
      buttons = [
        LiveButton.reject(onTap: onTapReject),
        LiveButton.pickUp(onTap: onTapPickup),
      ];
    } else if (callState == CallState.call || callState == CallState.connecting) {
      buttons = [
        LiveButton.microphone(on: enabledMicrophone, onTap: _toggleMic),
        LiveButton.cancel(onTap: onTapCancel),
        LiveButton.speaker(on: enabledSpeaker, onTap: _toggleSpeaker),
      ];
    } else {
      buttons = [
        LiveButton.microphone(on: enabledMicrophone, onTap: _toggleMic),
        if (_isVideo)
          LiveButton(
            text: StrRes.camera,
            icon: ImageRes.liveCameraOn,
            onTap: _toggleCamera,
          ),
        LiveButton(
          text: StrRes.inviteMembersToCall,
          icon: ImageRes.addMember,
          onTap: _inviteMore,
        ),
        LiveButton.hungUp(onTap: () => onTapHangup(true)),
        LiveButton.speaker(on: enabledSpeaker, onTap: _toggleSpeaker),
      ];
    }
    return Padding(
      padding: EdgeInsets.only(bottom: 26.h, top: 10.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: buttons,
      ),
    );
  }
}

/// 邀请成员面板
class _InviteMemberSheet extends StatefulWidget {
  const _InviteMemberSheet({
    required this.members,
    required this.onChanged,
    required this.onClose,
  });

  final List<GroupMembersInfo> members;
  final ValueChanged<List<String>> onChanged;
  final ValueChanged<List<String>?> onClose;

  @override
  State<_InviteMemberSheet> createState() => _InviteMemberSheetState();
}

class _InviteMemberSheetState extends State<_InviteMemberSheet> {
  final _selected = <String>{};

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 460.h,
      decoration: BoxDecoration(
        color: Styles.c_FFFFFF,
        borderRadius: BorderRadius.vertical(top: Radius.circular(14.r)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 14.h, 12.w, 8.h),
              child: Row(
                children: [
                  Expanded(
                    child: '邀请成员'.toText..style = Styles.ts_0C1C33_17sp_semibold,
                  ),
                  GestureDetector(
                    onTap: () {
                      if (_selected.isEmpty) {
                        widget.onClose(null);
                      } else {
                        widget.onClose(_selected.toList());
                      }
                    },
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
                      decoration: BoxDecoration(
                        color: _selected.isEmpty
                            ? const Color(0xFFF0F2F6)
                            : const Color(0xFF07C160),
                        borderRadius: BorderRadius.circular(4.r),
                      ),
                      child: (_selected.isEmpty ? '取消' : '邀请(${_selected.length})').toText
                        ..style = TextStyle(
                          fontSize: 14.sp,
                          color: _selected.isEmpty ? Styles.c_8E9AB0 : Colors.white,
                        ),
                    ),
                  ),
                ],
              ),
            ),
            Container(height: .5, color: const Color(0xFFEDEFF2)),
            Expanded(
              child: ListView.builder(
                itemCount: widget.members.length,
                itemBuilder: (_, index) {
                  final info = widget.members[index];
                  final uid = info.userID!;
                  final checked = _selected.contains(uid);
                  return InkWell(
                    onTap: () {
                      setState(() {
                        checked ? _selected.remove(uid) : _selected.add(uid);
                      });
                      widget.onChanged(_selected.toList());
                    },
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
                      child: Row(
                        children: [
                          AvatarView(
                            width: 40.w,
                            height: 40.h,
                            url: info.faceURL,
                            text: info.nickname,
                            textStyle: Styles.ts_FFFFFF_12sp,
                            borderRadius: BorderRadius.circular(4.r),
                          ),
                          12.horizontalSpace,
                          Expanded(
                            child: (info.nickname ?? '').toText
                              ..style = Styles.ts_0C1C33_17sp
                              ..maxLines = 1
                              ..overflow = TextOverflow.ellipsis,
                          ),
                          Icon(
                            checked ? Icons.check_circle : Icons.radio_button_unchecked,
                            size: 22.w,
                            color: checked ? const Color(0xFF07C160) : const Color(0xFFC8CDD4),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
