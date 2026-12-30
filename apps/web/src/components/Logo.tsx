type LogoProps = {
  size?: number
  showName?: boolean
}

export function LogoMark({ size = 40 }: { size?: number }) {
  return (
    <svg viewBox="0 0 64 64" width={size} height={size} aria-hidden="true">
      <path d="M22 46V16L46 48V16" fill="none" stroke="#17130e" strokeWidth="6" strokeLinecap="round" strokeLinejoin="round" />
      <ellipse cx="15" cy="47" rx="8" ry="5.5" transform="rotate(-20 15 47)" fill="var(--color-accent)" stroke="#17130e" strokeWidth="1.5" />
    </svg>
  )
}

export function Logo({ size = 40, showName = true }: LogoProps) {
  return (
    <span className="inline-flex items-center gap-2.5">
      <LogoMark size={size} />
      {showName && (
        <span className="font-display font-semibold tracking-tight text-ink" style={{ fontSize: size * 0.74 }}>
          notare
        </span>
      )}
    </span>
  )
}
