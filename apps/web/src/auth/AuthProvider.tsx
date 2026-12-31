import { createClient, type Session, type SupabaseClient } from '@supabase/supabase-js'
import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState, type ReactNode } from 'react'
import { ApiClient, ApiError } from '../api/apiClient'
import { pickActiveRole, readStoredRole, storeRole } from './activeRole'
import { brand } from '../brand'
import { env } from './env'
import { readCachedProfile, storeProfile } from './profileStorage'
import { passwordSaveMessage } from '../lib/passwordForm'

export interface Profile {
  id: string
  name: string
  roles: string[]
  role: string | null
  schoolId: string | null
  schoolName: string | null
  permissions: string[]
  teacherId?: number | null
}

interface AuthState {
  ready: boolean
  session: Session | null
  profile: Profile | null
  profileError: string | null
  activeRole: string | null
  can: (permission: string) => boolean
  setActiveRole: (role: string) => void
  api: ApiClient
  renameSelf: (name: string) => Promise<string | null>
  needsPassword: boolean
  needsRoleChoice: boolean
  signIn: (email: string, password: string) => Promise<string | null>
  requestPasswordReset: (login: string) => Promise<string | null>
  confirmPasswordReset: (token: string, password: string) => Promise<string | null>
  confirmEmail: (token: string) => Promise<string | null>
  changePassword: (current: string, next: string) => Promise<string | null>
  changePhone: (phone: string, currentPassword: string) => Promise<string | null>
  saveEmail: (email: string, currentPassword: string) => Promise<string | null>
  acceptInvite: (email: string, code: string) => Promise<string | null>
  savePassword: (password: string) => Promise<string | null>
  signOut: () => Promise<void>
}

const AuthContext = createContext<AuthState | null>(null)

const RECOVERY_KEY = `${brand.storageKeyPrefix}.recovering`
const ROLE_CHOSEN_KEY = `${brand.storageKeyPrefix}.roleChosenBy`
const NETWORK_FAILURE = 'Não foi possível entrar. Verifique a internet.'

function isNetworkFailure(error: { status?: number; name?: string }): boolean {
  return error.name === 'AuthRetryableFetchError' || error.status === undefined || error.status === 0 || error.status >= 500
}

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
  const [recovering, setRecoveringState] = useState(() => sessionStorage.getItem(RECOVERY_KEY) === '1')
  const setRecovering = useCallback((value: boolean) => {
    if (value) sessionStorage.setItem(RECOVERY_KEY, '1')
    else sessionStorage.removeItem(RECOVERY_KEY)
    setRecoveringState(value)
  }, [])
  const [roleChosenBy, setRoleChosenByState] = useState<string | null>(() => sessionStorage.getItem(ROLE_CHOSEN_KEY))
  const setRoleChosenBy = useCallback((userId: string | null) => {
    if (userId) sessionStorage.setItem(ROLE_CHOSEN_KEY, userId)
    else sessionStorage.removeItem(ROLE_CHOSEN_KEY)
    setRoleChosenByState(userId)
  }, [])
  const lastUser = useRef<string | null>(null)

  useEffect(() => {
    void supabase.auth.getSession().then(({ data }) => {
      setSession(data.session)
      setReady(true)
    })
    const { data } = supabase.auth.onAuthStateChange((event, next) => {
      if (event === 'PASSWORD_RECOVERY') setRecovering(true)
      if (event === 'SIGNED_OUT') {
        setRecovering(false)
        setRoleChosenBy(null)
      }
      setSession(next)
    })
    return () => data.subscription.unsubscribe()
  }, [supabase, setRecovering, setRoleChosenBy])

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
      .then(async (first) => {
        const role = pickActiveRole(first.roles, readStoredRole())
        if (!role) return { loaded: first, role }
        api.role = role
        return { loaded: first.role === role ? first : await api.get<Profile>('/profile'), role }
      })
      .then(({ loaded, role }) => {
        if (!active) return
        if (!role) {
          setProfileError('Seu login não tem um perfil ativo numa escola.')
          setProfile(null)
          storeProfile(PROFILE_CACHE_KEY, userId, null)
          return
        }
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
      can: (permission) => activeRole === 'owner' || (profile?.permissions ?? []).includes(permission),
      setActiveRole: (role) => {
        if (!profile?.roles.includes(role)) return
        api.clearCache()
        api.role = role
        storeRole(role)
        setActiveRoleState(role)
        if (session) setRoleChosenBy(session.user.id)
        setProfile({ ...profile, permissions: [] })
        void api.get<Profile>('/profile').then((loaded) => {
          if (api.role !== role) return
          if (session) storeProfile(PROFILE_CACHE_KEY, session.user.id, loaded)
          setProfile(loaded)
        }).catch((failure) => {
          if (api.role === role) setProfileError(failure instanceof ApiError ? failure.message : 'Não foi possível carregar o seu perfil.')
        })
      },
      needsRoleChoice: !!profile && !!session && profile.roles.length > 1 && roleChosenBy !== session.user.id,
      api,
      renameSelf: async (name) => {
        try {
          const saved = await api.put<Profile>('/profile/name', { name })
          if (session) storeProfile(PROFILE_CACHE_KEY, session.user.id, saved)
          setProfile(saved)
          return null
        } catch (failure) {
          return failure instanceof ApiError ? failure.message : 'Não foi possível salvar o nome. Verifique a internet.'
        }
      },
      signIn: async (email, password) => {
        const { error } = await supabase.auth.signInWithPassword({ email, password })
        return error ? 'E-mail, telefone ou senha incorretos.' : null
      },
      needsPassword: recovering || session?.user.user_metadata?.needs_password === true,
      requestPasswordReset: async (login) => {
        try {
          await api.postPublic('/password-reset/request', { login })
          return null
        } catch (failure) {
          return failure instanceof ApiError ? failure.message : 'Não foi possível enviar. Verifique a internet.'
        }
      },
      confirmPasswordReset: async (token, password) => {
        try {
          await api.postPublic('/password-reset/confirm', { token, password })
          return null
        } catch (failure) {
          return failure instanceof ApiError ? failure.message : 'Não foi possível salvar a senha. Verifique a internet.'
        }
      },
      confirmEmail: async (token) => {
        try {
          await api.postPublic('/profile/email/confirm', { token })
          return null
        } catch (failure) {
          return failure instanceof ApiError ? failure.message : 'Não foi possível confirmar. Verifique a internet.'
        }
      },
      changePassword: async (current, next) => {
        const login = session?.user.email
        if (!login) return 'Sua sessão expirou. Entre de novo.'
        const check = await supabase.auth.signInWithPassword({ email: login, password: current })
        if (check.error) return isNetworkFailure(check.error) ? 'Não foi possível conferir a senha. Verifique a internet.' : 'A senha atual não confere.'
        const { error } = await supabase.auth.updateUser({ password: next })
        return error ? passwordSaveMessage(error) : null
      },
      changePhone: async (phone, currentPassword) => {
        try {
          await api.put('/profile/phone', { phone, currentPassword })
          await supabase.auth.refreshSession()
          return null
        } catch (failure) {
          return failure instanceof ApiError ? failure.message : 'Não foi possível salvar. Verifique a internet.'
        }
      },
      saveEmail: async (email, currentPassword) => {
        try {
          await api.put('/profile/email', { email, currentPassword })
          return null
        } catch (failure) {
          return failure instanceof ApiError ? failure.message : 'Não foi possível salvar. Verifique a internet.'
        }
      },
      acceptInvite: async (email, code) => {
        const invite = await supabase.auth.verifyOtp({ email, token: code, type: 'invite' })
        if (!invite.error) return null
        if (invite.error.status === 429) return 'Muitas tentativas. Espere alguns minutos e tente de novo.'
        if (isNetworkFailure(invite.error)) return NETWORK_FAILURE
        const recovery = await supabase.auth.verifyOtp({ email, token: code, type: 'recovery' })
        if (!recovery.error) return null
        if (recovery.error.status === 429) return 'Muitas tentativas. Espere alguns minutos e tente de novo.'
        return isNetworkFailure(recovery.error) ? NETWORK_FAILURE : 'Código inválido ou já usado. Peça um novo ao administrador.'
      },
      savePassword: async (password) => {
        const { error } = await supabase.auth.updateUser({ password, data: { needs_password: false } })
        if (error) return passwordSaveMessage(error)
        setRecovering(false)
        return null
      },
      signOut: async () => {
        await supabase.auth.signOut()
      },
    }),
    [ready, session, profile, profileError, activeRole, recovering, setRecovering, roleChosenBy, setRoleChosenBy, api, supabase],
  )

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}

export function useAuth(): AuthState {
  const context = useContext(AuthContext)
  if (!context) throw new Error('useAuth fora do AuthProvider.')
  return context
}
