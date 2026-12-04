import { LoadingOutlined } from "@ant-design/icons";
import clsx from "clsx";
import { t } from "i18next";
import { FC, useEffect, useRef, useState } from "react";

import { IMessageItemProps } from ".";
import styles from "./message-item.module.scss";

/** 语音气泡图标：一个点 + 三条向右展开的声波，对齐手机端样式 */
const VoiceWaveIcon: FC<{ className?: string }> = ({ className }) => (
  <svg
    className={className}
    width="1em"
    height="1em"
    viewBox="0 0 24 24"
    fill="none"
    stroke="currentColor"
    strokeWidth={2.2}
    strokeLinecap="round"
    aria-hidden="true"
  >
    <circle cx="4.2" cy="12" r="1.9" fill="currentColor" stroke="none" />
    <path d="M9 9.3a3.8 3.8 0 0 1 0 5.4" />
    <path d="M12.6 6.3a8 8 0 0 1 0 11.4" />
    {/* <path d="M16.2 3.5a12 12 0 0 1 0 17" /> */}
  </svg>
);

/**
 * 全局只允许一条语音在播：点第二条时先把第一条停掉，
 * 否则多人语音会叠在一起。
 */
let activeAudio: HTMLAudioElement | null = null;

const stopActiveAudio = () => {
  if (!activeAudio) return;
  try {
    activeAudio.pause();
    activeAudio.currentTime = 0;
  } catch {
    // 浏览器在不合法的播放状态下会抛异常，这里不影响后续操作
  }
  activeAudio = null;
};

/**
 * 语音消息（MessageType.VoiceMessage = 103）。
 *
 * 手机端（flutter）录音格式是 m4a / AAC-LC（见 openim_common/utils/voice_record.dart），
 * 发送时 SDK 会把文件传到对象存储，`soundElem.sourceUrl` 就是可公网访问的地址，
 * 浏览器 `<audio>` 能直接播。`soundPath` 只在原生端有本地文件时才有效，这里仅作兜底。
 */
const VoiceMessageRender: FC<IMessageItemProps> = ({ message, isSender }) => {
  const soundElem = message.soundElem;
  const duration = Math.max(0, Math.floor(soundElem?.duration ?? 0));
  const url = soundElem?.sourceUrl || soundElem?.soundPath || "";

  const audioRef = useRef<HTMLAudioElement | null>(null);
  const [playing, setPlaying] = useState(false);
  const [loading, setLoading] = useState(false);
  const [failed, setFailed] = useState(false);

  // 组件销毁（切换会话、消息被撤回）时立刻停止播放，避免声音残留
  useEffect(
    () => () => {
      const audio = audioRef.current;
      if (!audio) return;
      audio.pause();
      audioRef.current = null;
      if (activeAudio === audio) activeAudio = null;
    },
    [],
  );

  const reset = () => {
    setPlaying(false);
    setLoading(false);
    if (audioRef.current && activeAudio === audioRef.current) activeAudio = null;
  };

  const toggle = async () => {
    if (!url) return;

    const current = audioRef.current;
    if (playing && current) {
      current.pause();
      current.currentTime = 0;
      reset();
      return;
    }

    stopActiveAudio();
    setFailed(false);

    // 每次播放都新建实例：复用已播放完的 audio，部分浏览器不会重新从 0 开始
    const audio = new Audio(url);
    audio.onended = reset;
    audio.onerror = () => {
      console.warn("[voice] 语音加载失败", url);
      setFailed(true);
      reset();
    };
    audioRef.current = audio;
    activeAudio = audio;

    try {
      setLoading(true);
      await audio.play();
      setPlaying(true);
    } catch (e) {
      // 自动播放策略、格式不支持、跨域被拦都会走到这里
      console.warn("[voice] 播放失败", e);
      setFailed(true);
      reset();
    } finally {
      setLoading(false);
    }
  };

  // 与 flutter 一致：时长 1~30 秒映射到 63~162px，太短太长的都夹住
  const width = 60 + Math.min(Math.max(duration, 1), 30) * 3.4;
  const iconNode = loading ? (
    <LoadingOutlined className="text-base" />
  ) : (
    <VoiceWaveIcon
      className={clsx(
        "text-base",
        playing && "animate-pulse",
        failed ? "text-red-500" : "text-[#3f5d78]",
      )}
    />
  );

  return (
    <div
      className={clsx(
        styles.bubble,
        "flex select-none items-center gap-2 !px-3 !py-2 text-sm text-[var(--text)]",
        url ? "cursor-pointer" : "cursor-not-allowed opacity-60",
      )}
      style={{ width, justifyContent: isSender ? "flex-end" : "flex-start" }}
      onClick={() => void toggle()}
      title={url ? undefined : t("messageDescription.voiceMessage")}
    >
      {!isSender && iconNode}
      <span>
        {duration > 0 ? `${duration}"` : t("messageDescription.voiceMessage")}
      </span>
      {isSender && iconNode}
    </div>
  );
};

export default VoiceMessageRender;
