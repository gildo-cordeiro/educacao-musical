import { brand } from '../brand'

export function Logo({ className }: { className?: string }) {
  return <img src={brand.logo} alt={brand.name} className={className ?? 'w-full rounded-xl'} />
}

export function LogoCompact() {
  return (
    <span className="inline-flex items-center gap-3">
      <img src={brand.icon} alt="" aria-hidden="true" className="size-11 rounded-xl border border-primary" />
      <span className="font-display text-xl font-medium text-sidebar-foreground">{brand.name}</span>
    </span>
  )
}
