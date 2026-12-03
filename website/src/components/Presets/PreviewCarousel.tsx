import {
  useRef,
  useState,
  type KeyboardEvent,
  type ReactNode,
  type TouchEvent,
} from "react";
import styles from "./styles.module.css";

export interface PreviewSlide {
  src: string;
  label: string;
}

interface Props {
  slides: PreviewSlide[];
  alt: string;
  ratio: number;
  children?: ReactNode;
}

function Arrow({ direction }: { direction: "prev" | "next" }): ReactNode {
  return (
    <svg
      width="22"
      height="22"
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="2.5"
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
    >
      <polyline
        points={direction === "prev" ? "15 18 9 12 15 6" : "9 18 15 12 9 6"}
      />
    </svg>
  );
}

export default function PreviewCarousel({
  slides,
  alt,
  ratio,
  children,
}: Props): ReactNode {
  const [index, setIndex] = useState(0);
  const touchStart = useRef<{ x: number; y: number } | null>(null);
  const count = slides.length;
  const multiple = count > 1;

  const go = (delta: number) =>
    setIndex((current) => (current + delta + count) % count);

  const onKeyDown = (event: KeyboardEvent<HTMLDivElement>) => {
    if (!multiple) return;
    if (event.key === "ArrowLeft") {
      event.preventDefault();
      go(-1);
    } else if (event.key === "ArrowRight") {
      event.preventDefault();
      go(1);
    }
  };

  const onTouchStart = (event: TouchEvent<HTMLDivElement>) => {
    touchStart.current = {
      x: event.touches[0].clientX,
      y: event.touches[0].clientY,
    };
  };

  const onTouchEnd = (event: TouchEvent<HTMLDivElement>) => {
    const start = touchStart.current;
    touchStart.current = null;
    if (!start || !multiple) return;
    const dx = event.changedTouches[0].clientX - start.x;
    const dy = event.changedTouches[0].clientY - start.y;
    if (Math.abs(dx) > Math.abs(dy) && Math.abs(dx) > 40) go(dx < 0 ? 1 : -1);
  };

  return (
    <div className={styles.carouselWrap}>
      <div
        className={`${styles.previewFrame} ${styles.carousel}`}
        style={{ aspectRatio: String(ratio) }}
        aria-roledescription={multiple ? "carousel" : undefined}
        tabIndex={multiple ? 0 : undefined}
        onKeyDown={onKeyDown}
        onTouchStart={onTouchStart}
        onTouchEnd={onTouchEnd}
      >
        {slides.map((slide, i) => (
          <img
            key={slide.src}
            src={slide.src}
            alt={i === 0 ? alt : `${alt}: ${slide.label}`}
            className={`${styles.carouselSlide} ${i === index ? styles.carouselSlideActive : ""}`}
            aria-hidden={i !== index}
            loading={i === 0 ? "eager" : "lazy"}
            draggable={false}
          />
        ))}
        {index === 0 && children}
        {multiple && (
          <>
            <button
              type="button"
              className={`${styles.carouselNav} ${styles.carouselPrev}`}
              onClick={() => go(-1)}
              aria-label="Previous preview"
            >
              <Arrow direction="prev" />
            </button>
            <button
              type="button"
              className={`${styles.carouselNav} ${styles.carouselNext}`}
              onClick={() => go(1)}
              aria-label="Next preview"
            >
              <Arrow direction="next" />
            </button>
          </>
        )}
      </div>
      {multiple && (
        <div
          className={styles.carouselTabs}
          role="tablist"
          aria-label="Previews"
        >
          {slides.map((slide, i) => (
            <button
              key={slide.src}
              type="button"
              role="tab"
              aria-selected={i === index}
              className={`${styles.carouselTab} ${i === index ? styles.carouselTabActive : ""}`}
              onClick={() => setIndex(i)}
            >
              {slide.label}
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
