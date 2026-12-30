import { Navigate, Outlet, Route, Routes } from 'react-router'
import { useAuth } from './auth/AuthProvider'
import { InvoicesPage } from './pages/InvoicesPage'
import { LoginPage } from './pages/LoginPage'
import { PayoutsPage } from './pages/PayoutsPage'

function RequireLogin() {
  const { ready, session } = useAuth()
  if (!ready) return <p className="p-4 text-muted">Carregando...</p>
  return session ? <Outlet /> : <Navigate to="/entrar" replace />
}

export function App() {
  return (
    <Routes>
      <Route path="/entrar" element={<LoginPage />} />
      <Route element={<RequireLogin />}>
        <Route path="/mensalidades" element={<InvoicesPage />} />
        <Route path="/repasses" element={<PayoutsPage />} />
      </Route>
      <Route path="*" element={<Navigate to="/mensalidades" replace />} />
    </Routes>
  )
}
