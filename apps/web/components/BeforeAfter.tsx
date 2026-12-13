'use client';

import { useState } from 'react';

/** One responsive source: the fallback `src` plus its `srcSet` candidates. */
export type ComparisonImage = {
  src: string;
  srcSet: string;
};

/**
 * Before/after image comparison slider. The "after" (brighter) image sits in a
 * clipped overlay whose width the range input controls; the inner <img> keeps
 * full container width so it isn't squished. Drag the handle to reveal the
 * difference.
 *
 * `width`/`height` are required, not optional: this widget was the home
 * page's LCP element before the 2026-11 redesign moved it far below the fold,
 * and without intrinsic dimensions `.ba-img { width:100%;
 * height:auto }` collapses the box to zero height until the bytes land, which
 * shifts the whole page (a Core Web Vitals failure). They describe the aspect
 * ratio, not the rendered size — CSS still caps the box at 1240px.
 *
 * On the home page both images stay eager: they are two halves of one widget,
 * and lazy-loading only the overlay would show a half-rendered slider on
 * first paint. Pass `lazy` where the slider sits far below the fold (the
 * guides): then BOTH load lazily, together, and neither gets a high fetch
 * priority or a preload in <head> that would compete with what is on screen.
 */
export default function BeforeAfter({
  before,
  after,
  width,
  height,
  beforeLabel = 'Now',
  afterLabel = 'With MaxCandela',
  beforeAlt,
  afterAlt,
  lazy = false,
  sizes = '(max-width: 1240px) 100vw, 1240px',
}: {
  before: ComparisonImage;
  after: ComparisonImage;
  width: number;
  height: number;
  beforeLabel?: string;
  afterLabel?: string;
  /** Each image gets its own description: they are two different pictures,
   *  and an empty alt on one is reported as "missing" by SEO crawlers. */
  beforeAlt: string;
  afterAlt: string;
  /** Load both images lazily, with no fetch priority (below-the-fold use). */
  lazy?: boolean;
  /** `sizes` for both images. The default is the home page's full-bleed box
   *  (capped at 1240px), so a phone picks 1240w and a 2× desktop 2480w. */
  sizes?: string;
}) {
  const [pos, setPos] = useState(50);
  const loading = lazy ? 'lazy' : undefined;

  return (
    <div className="ba">
      {/* Base = "after" (bright); sets the box size and shows on the right. */}
      <img
        className="ba-img"
        src={after.src}
        srcSet={after.srcSet}
        sizes={sizes}
        width={width}
        height={height}
        alt={afterAlt}
        loading={loading}
        fetchPriority={lazy ? undefined : 'high'}
        decoding="async"
        draggable={false}
      />

      {/* "Before" (dark) overlays the LEFT side, clipped to `pos`%. */}
      <div className="ba-after" style={{ width: `${pos}%` }}>
        <img
          className="ba-img"
          src={before.src}
          srcSet={before.srcSet}
          sizes={sizes}
          width={width}
          height={height}
          alt={beforeAlt}
          loading={loading}
          decoding="async"
          draggable={false}
        />
      </div>

      <span className="ba-tag ba-tag-left">{beforeLabel}</span>
      <span className="ba-tag ba-tag-right">{afterLabel}</span>

      <div className="ba-divider" style={{ left: `${pos}%` }} aria-hidden="true">
        <span className="ba-handle">⟨ ⟩</span>
      </div>

      <input
        className="ba-range"
        type="range"
        min={0}
        max={100}
        value={pos}
        onChange={(e) => setPos(Number(e.target.value))}
        aria-label="Drag to compare normal brightness with MaxCandela"
      />
    </div>
  );
}
