import { brand } from '../brand'

type LogoProps = {
  size?: number
  showName?: boolean
}

const BARS = [
  { x: 6.5, y: 22, height: 20 },
  { x: 17.5, y: 12, height: 40 },
  { x: 28.5, y: 4, height: 56, accent: true },
  { x: 39.5, y: 16, height: 32 },
  { x: 50.5, y: 24, height: 16 },
]

export function LogoMark({ size = 40 }: { size?: number }) {
  return (
    <svg viewBox="0 0 64 64" width={size} height={size} aria-hidden="true">
      {BARS.map((bar) => (
        <rect
          key={bar.x}
          x={bar.x}
          y={bar.y}
          width="7"
          height={bar.height}
          rx="3.5"
          fill={bar.accent ? 'var(--color-primary)' : '#17130e'}
        />
      ))}
    </svg>
  )
}

export function Logo({ size = 40, showName = true }: LogoProps) {
  return (
    <span className="inline-flex items-center gap-2.5">
      <LogoMark size={size} />
      {showName && (
        <span className="font-semibold tracking-tight text-ink" style={{ fontSize: size * 0.78 }}>
          {brand.wordmark}
        </span>
      )}
    </span>
  )
}
