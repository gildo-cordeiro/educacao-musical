import { Navigate, Outlet, Route, Routes } from 'react-router'
import { useAuth } from './auth/AuthProvider'
import { AppShell } from './components/AppShell'
import { firstRoute } from './nav/navigation'
import { InvoicesPage } from './pages/InvoicesPage'
import { EnrollmentsPage } from './pages/EnrollmentsPage'
import { ChooseProfilePage } from './pages/ChooseProfilePage'
import { ConfirmEmailPage } from './pages/ConfirmEmailPage'
import { ForgotPasswordPage } from './pages/ForgotPasswordPage'
import { ProfilePage } from './pages/ProfilePage'
import { ResetPasswordPage } from './pages/ResetPasswordPage'
import { InvitePage } from './pages/InvitePage'
import { SetPasswordPage } from './pages/SetPasswordPage'
import { HomePage } from './pages/HomePage'
import { LeadsPage } from './pages/LeadsPage'
import { SchoolPage } from './pages/SchoolPage'
import { AgendaPage } from './pages/AgendaPage'
import { LoginPage } from './pages/LoginPage'
import { MenuPage } from './pages/MenuPage'
import { MyPayoutsPage } from './pages/MyPayoutsPage'
import { PayoutsPage } from './pages/PayoutsPage'
import { PermissionsPage } from './pages/PermissionsPage'
import { CatalogPage } from './pages/CatalogPage'
import { TeachersPage } from './pages/TeachersPage'
import { StudentPage } from './pages/StudentPage'
import { StudentsPage } from './pages/StudentsPage'

function RequireLogin() {
  const { ready, session, needsPassword, needsRoleChoice } = useAuth()
  if (!ready) return <p className="p-4 text-muted-foreground">Carregando...</p>
  if (!session) return <Navigate to="/entrar" replace />
  if (needsPassword) return <SetPasswordPage />
  return needsRoleChoice ? <ChooseProfilePage /> : <Outlet />
}

function Home() {
  const { activeRole, profile, profileError } = useAuth()
  if (!activeRole && !profileError) return null
  return <Navigate to={firstRoute(activeRole, profile?.permissions ?? [])} replace />
}

export function App() {
  return (
    <Routes>
      <Route path="/entrar" element={<LoginPage />} />
      <Route path="/esqueci-a-senha" element={<ForgotPasswordPage />} />
      <Route path="/redefinir-senha" element={<ResetPasswordPage />} />
      <Route path="/confirmar-email" element={<ConfirmEmailPage />} />
      <Route path="/convite" element={<InvitePage />} />
      <Route element={<RequireLogin />}>
        <Route element={<AppShell />}>
          <Route path="/inicio" element={<HomePage />} />
          <Route path="/mensalidades" element={<InvoicesPage />} />
          <Route path="/repasses" element={<PayoutsPage />} />
          <Route path="/meus-repasses" element={<MyPayoutsPage />} />
          <Route path="/permissoes" element={<PermissionsPage />} />
          <Route path="/alunos" element={<StudentsPage />} />
          <Route path="/alunos/:id" element={<StudentPage />} />
          <Route path="/matriculas" element={<EnrollmentsPage />} />
          <Route path="/horarios" element={<Navigate to="/aulas" replace />} />
          <Route path="/interessados" element={<LeadsPage />} />
          <Route path="/escola" element={<SchoolPage />} />
          <Route path="/aulas" element={<AgendaPage />} />
          <Route path="/professores" element={<TeachersPage />} />
          <Route path="/catalogo" element={<CatalogPage />} />
          <Route path="/menu" element={<MenuPage />} />
          <Route path="/perfil" element={<ProfilePage />} />
          <Route path="*" element={<Home />} />
        </Route>
      </Route>
    </Routes>
  )
}
