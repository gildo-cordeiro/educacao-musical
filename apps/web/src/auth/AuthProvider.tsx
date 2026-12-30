import { createClient, type Session, type SupabaseClient } from '@supabase/supabase-js'
import { createContext, useContext, useEffect, useMemo, useRef, useState, type ReactNode } from 'react'
import { ApiClient, ApiError } from '../api/apiClient'
import { pickActiveRole, readStoredRole, storeRole } from './activeRole'
import { brand } from '../brand'
import { env } from './env'
import { readCachedProfile, storeProfile } from './profileStorage'

export interface Profile {
  id: string
  name: string
  roles: string[]
  role: string | null
  schoolId: string | null
  schoolName: string | null
}

interface AuthState {
  ready: boolean
  session: Session | null
  profile: Profile | null
  profileError: string | null
  activeRole: string | null
  setActiveRole: (role: string) => void
  api: ApiClient
  signIn: (email: string, password: string) => Promise<string | null>
  signOut: () => Promise<void>
}

const AuthContext = createContext<AuthState | null>(null)

const PROFILE_CACHE_KEY = `${brand.storageKeyPrefix}.profile`

export function AuthProvider({ children }: { children: ReactNode }) {
  const supabase = useMemo<SupabaseClient>(() => createClient(env.supabaseUrl(), env.supabaseKey()), [])
  const api = useMemo(
    () => new ApiClient(env.apiUrl(), async () => (await supabase.auth.getSession()).data.session?.access_token ?? null),
    [supabase],
  )
  const [ready, setReady] = useState(false)
  const [session, setSession] = useState<Session | null>(null)
  const [profile, setProfile] = useState<Profile | null>(null)
  const [profileError, setProfileError] = useState<string | null>(null)
  const [activeRole, setActiveRoleState] = useState<string | null>(null)
  const lastUser = useRef<string | null>(null)

  useEffect(() => {
    void supabase.auth.getSession().then(({ data }) => {
      setSession(data.session)
      setReady(true)
    })
    const { data } = supabase.auth.onAuthStateChange((_event, next) => setSession(next))
    return () => data.subscription.unsubscribe()
  }, [supabase])

  useEffect(() => {
    if (!session) {
      setProfile(null)
      setProfileError(null)
      setActiveRoleState(null)
      api.role = null
      api.clearCache()
      storeProfile(PROFILE_CACHE_KEY, '', null)
      lastUser.current = null
      return
    }
    let active = true
    const userId = session.user.id
    const cached = readCachedProfile(PROFILE_CACHE_KEY, userId)
    if (lastUser.current !== userId) {
      api.role = null
      api.clearCache()
      setProfile(null)
      setActiveRoleState(null)
      lastUser.current = userId
    }
    const cachedRole = cached ? pickActiveRole(cached.roles, readStoredRole()) : null
    if (cached && cachedRole) {
      api.role = cachedRole
      setActiveRoleState(cachedRole)
      setProfile((current) => current ?? cached)
    }
    api
      .get<Profile>('/profile')
      .then((loaded) => {
        if (!active) return
        const role = pickActiveRole(loaded.roles, readStoredRole())
        if (!role) {
          setProfileError('Seu login não tem um perfil ativo numa escola.')
          setProfile(null)
          storeProfile(PROFILE_CACHE_KEY, userId, null)
          return
        }
        api.role = role
        setActiveRoleState(role)
        setProfileError(null)
        storeProfile(PROFILE_CACHE_KEY, userId, loaded)
        setProfile((current) => (current && JSON.stringify(current) === JSON.stringify(loaded) && role === cachedRole ? current : loaded))
      })
      .catch((failure: unknown) => {
        if (!active) return
        setProfile(null)
        setProfileError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar o seu perfil.')
      })
    return () => {
      active = false
    }
  }, [session, api])

  const value = useMemo<AuthState>(
    () => ({
      ready,
      session,
      profile,
      profileError,
      activeRole,
      setActiveRole: (role) => {
        if (!profile?.roles.includes(role)) return
        api.clearCache()
        api.role = role
        storeRole(role)
        setActiveRoleState(role)
      },
      api,
      signIn: async (email, password) => {
        const { error } = await supabase.auth.signInWithPassword({ email, password })
        return error ? 'E-mail, telefone ou senha incorretos.' : null
      },
      signOut: async () => {
        await supabase.auth.signOut()
      },
    }),
    [ready, session, profile, profileError, activeRole, api, supabase],
  )

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}

export function useAuth(): AuthState {
  const context = useContext(AuthContext)
  if (!context) throw new Error('useAuth fora do AuthProvider.')
  return context
}
