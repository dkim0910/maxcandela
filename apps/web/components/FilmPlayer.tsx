'use client';

import { useRef, useState } from 'react';
import { flushSync } from 'react-dom';

/* The home page's film player (2026-12-22, the pattern of the maintainer's
   other sites). Until it starts, the native controls are off and one button
   covers the whole frame, so a click anywhere on the title card plays it; the
   first play, by that button or otherwise, brings the controls back. play()
   runs inside the click, so mobile Safari allows it. `preload="none"` with
   the poster: nothing is downloaded until a visitor asks for it. The captions
   are burned into the picture, so it reads with the sound off too. */
export default function FilmPlayer({ src, poster, length }: { src: string; poster: string; length: string }) {
  const video = useRef<HTMLVideoElement>(null);
  const [started, setStarted] = useState(false);
  const start = () => {
    // Rendered at once, so the video has its controls and can take the keyboard
    // focus that leaves with the button.
    flushSync(() => setStarted(true));
    video.current?.focus({ preventScroll: true });
    void video.current?.play().catch(() => {});
  };
  return (
    <div className="film-player">
      <video
        ref={video}
        controls={started}
        preload="none"
        playsInline
        poster={poster}
        width={1920}
        height={1080}
        aria-label="Video: how MaxCandela works, narrated, with captions"
        onPlay={() => setStarted(true)}
      >
        <source src={src} type="video/mp4" />
      </video>
      {!started && (
        <button type="button" className="film-cover" onClick={start} aria-label="Play the video: how MaxCandela works">
          <span className="film-watch">
            <svg viewBox="0 0 24 24" width="16" height="16" fill="currentColor" aria-hidden="true">
              <path d="M8 5.14v13.72a1 1 0 0 0 1.52.85l10.6-6.86a1 1 0 0 0 0-1.7L9.52 4.29A1 1 0 0 0 8 5.14z" />
            </svg>
            Watch · {length}
          </span>
        </button>
      )}
    </div>
  );
}
