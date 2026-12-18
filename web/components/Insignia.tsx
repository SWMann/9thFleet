import type { Service } from "@/lib/member";

/**
 * Rank insignia, drawn for the fleet: stripes and chevrons for the Navy, and
 * chevrons, bars and stars for the Army and the Marines. Simple shapes on a
 * 48 by 48 grid, in brass. Decorative: the grade's name is beside it.
 */

const BRASS = "#cfb27a";
const STAR = "M0-5L1.2-1.6L4.8-1.5L1.9.6L2.9 4L0 2L-2.9 4L-1.9.6L-4.8-1.5L-1.2-1.6Z";

function Star({ x, y, scale = 1 }: { x: number; y: number; scale?: number }) {
  return <path d={STAR} transform={`translate(${x} ${y}) scale(${scale})`} fill={BRASS} />;
}

/** Chevrons, the point down for the Navy and up for the others. */
function Chevrons({ count, top, down }: { count: number; top: number; down: boolean }) {
  return (
    <g fill="none" stroke={BRASS} strokeWidth="3.4" strokeLinejoin="miter" strokeLinecap="butt">
      {Array.from({ length: count }, (_, i) => {
        const y = top + i * 7;
        return <path key={i} d={down ? `M9 ${y}L24 ${y + 9}L39 ${y}` : `M9 ${y + 9}L24 ${y}L39 ${y + 9}`} />;
      })}
    </g>
  );
}

/** Rockers: arcs under the chevrons. */
function Rockers({ count, top }: { count: number; top: number }) {
  return (
    <g fill="none" stroke={BRASS} strokeWidth="3">
      {Array.from({ length: count }, (_, i) => {
        const y = top + i * 5;
        return <path key={i} d={`M9 ${y}Q24 ${y + 9} 39 ${y}`} />;
      })}
    </g>
  );
}

/** Sleeve stripes, widest first: 4 is a full stripe, 2 a half, 7 a broad one. */
function Stripes({ widths, top }: { widths: number[]; top: number }) {
  const tops = widths.map((_, i) => top + widths.slice(0, i).reduce((sum, height) => sum + height + 3, 0));
  return (
    <g fill={BRASS}>
      {widths.map((height, i) => (
        <rect key={i} x="8" y={tops[i]} width="32" height={height} />
      ))}
    </g>
  );
}

function navy(code: string) {
  const n = Number(code.slice(1));
  if (code === "OC") {
    return (
      <>
        <Star x={24} y={14} scale={1.1} />
        <rect x="8" y="27" width="32" height="2" fill={BRASS} />
      </>
    );
  }
  if (code.startsWith("E")) {
    if (n <= 3) {
      return (
        <g transform="rotate(-28 24 24)" fill={BRASS}>
          {Array.from({ length: n }, (_, i) => (
            <rect key={i} x="9" y={24 - (n * 7 - 3) / 2 + i * 7} width="30" height="4" />
          ))}
        </g>
      );
    }
    const chevrons = n === 7 ? 3 : n - 3;
    return (
      <>
        <Star x={24} y={8} />
        <Chevrons count={chevrons} top={15} down />
        {n === 7 ? <Rockers count={1} top={41} /> : null}
      </>
    );
  }
  const stripes: Record<number, number[]> = {
    1: [4],
    2: [4, 2],
    3: [4, 4],
    4: [4, 2, 4],
    5: [4, 4, 4],
    6: [4, 4, 4, 4],
    7: [7],
    8: [7, 4],
    9: [7, 4, 4],
    10: [7, 4, 4, 4],
  };
  const widths = stripes[n] ?? [4];
  return (
    <>
      <Star x={24} y={9} scale={1.1} />
      <Stripes widths={widths} top={18} />
    </>
  );
}

function ground(code: string) {
  const n = Number(code.slice(1));
  if (code === "OC") {
    return <rect x="20" y="10" width="8" height="28" fill="none" stroke={BRASS} strokeWidth="2" />;
  }
  if (code.startsWith("E")) {
    if (n === 1) return <rect x="9" y="22" width="30" height="4" fill={BRASS} />;
    const chevrons = Math.min(n - 1, 3);
    const rockers = Math.max(0, n - 4);
    const top = rockers > 0 ? 6 : 24 - (chevrons * 7 + 2) / 2;
    return (
      <>
        <Chevrons count={chevrons} top={top} down={false} />
        {rockers > 0 ? <Rockers count={rockers} top={top + chevrons * 7 + 6} /> : null}
      </>
    );
  }
  if (n <= 3) {
    return (
      <g fill={BRASS}>
        {Array.from({ length: n }, (_, i) => (
          <rect key={i} x={24 - (n * 9 - 4) / 2 + i * 9} y="10" width="5" height="28" />
        ))}
      </g>
    );
  }
  if (n <= 6) {
    const bars = n - 4;
    return (
      <>
        <path d="M24 9L32 20L24 31L16 20Z" fill={BRASS} />
        {Array.from({ length: bars }, (_, i) => (
          <rect key={i} x={24 - (bars * 12 - 4) / 2 + i * 12} y="35" width="8" height="4" fill={BRASS} />
        ))}
      </>
    );
  }
  const stars = n - 6;
  return (
    <>
      {Array.from({ length: stars }, (_, i) => (
        <Star key={i} x={24 - ((stars - 1) * 10) / 2 + i * 10} y={24} scale={1} />
      ))}
    </>
  );
}

export function Insignia({ code, service, size = 48 }: { code: string; service: Service; size?: number }) {
  return (
    <svg className="insignia" viewBox="0 0 48 48" width={size} height={size} aria-hidden="true" focusable="false">
      {service === "navy" ? navy(code) : ground(code)}
    </svg>
  );
}
