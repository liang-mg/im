import { PlayCircleFilled } from "@ant-design/icons";
import { FC, useState } from "react";

import { secondsToMS } from "@/utils/common";

import { IMessageItemProps } from ".";

const VideoMessageRender: FC<IMessageItemProps> = ({ message }) => {
  const [playing, setPlaying] = useState(false);
  const video = message.videoElem;
  const url = video?.videoUrl || video?.videoPath;

  if (playing && url) {
    return (
      <video
        className="max-h-[260px] max-w-[280px] rounded-md bg-black"
        src={url}
        controls
        autoPlay
      />
    );
  }

  return (
    <div
      className="relative h-[140px] w-[220px] cursor-pointer overflow-hidden rounded-md bg-black/80"
      onClick={() => setPlaying(true)}
    >
      {video?.snapshotUrl && (
        <img
          src={video.snapshotUrl}
          alt="video snapshot"
          className="h-full w-full object-cover"
        />
      )}
      <PlayCircleFilled className="absolute left-1/2 top-1/2 -translate-x-1/2 -translate-y-1/2 text-4xl text-white/90" />
      {Boolean(video?.duration) && (
        <span className="absolute bottom-1 right-2 rounded bg-black/60 px-1 text-xs text-white">
          {secondsToMS(video?.duration ?? 0)}
        </span>
      )}
    </div>
  );
};

export default VideoMessageRender;
