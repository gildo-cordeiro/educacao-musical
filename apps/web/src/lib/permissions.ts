export interface PermissionInfo {
  label: string
  hint?: string
  isNew?: boolean
}

export const PERMISSION_GROUPS: Record<string, string> = {
  students: 'Alunos',
  enrollments: 'Matrículas',
  leads: 'Interessados',
  lessons: 'Agenda e aulas',
  finance: 'Financeiro',
  school: 'Escola',
}

export const PERMISSIONS: Record<string, PermissionInfo> = {
  students_view_own: { label: 'Ver os próprios alunos', hint: 'Quem tem matrícula com ele.' },
  students_view_others: { label: 'Ver alunos de outros professores' },
  students_manage: { label: 'Cadastrar e editar alunos', hint: 'Inclui os dados do responsável e mostra todos os alunos da escola.' },
  guardian_cpf_view: { label: 'Ver o CPF do responsável', hint: 'Quem pode cadastrar alunos também lê o CPF no banco, mas só vê na tela com esta chave.' },
  students_delete: { label: 'Excluir aluno' },
  enrollments_view_own: { label: 'Ver as próprias matrículas', hint: 'Plano, horários e situação.' },
  enrollment_fee_view: { label: 'Ver o valor da mensalidade', hint: 'Na matrícula e na ficha do aluno. Quem pode criar ou encerrar matrículas lê o valor no banco.' },
  enrollments_manage: { label: 'Criar e editar matrículas', hint: 'Só com os horários e as matrículas dele; a mensalidade vem do plano.' },
  enrollments_end_delete: { label: 'Encerrar e excluir matrículas' },
  trial_result: { label: 'Registrar o resultado da aula experimental', hint: 'Só dos interessados dele.' },
  leads_manage: { label: 'Cadastrar interessados e converter em aluno', hint: 'Só os interessados dele. Para converter em aluno, também precisa de "Cadastrar e editar alunos".' },
  attendance_record: { label: 'Registrar aula e presença', hint: 'Só nas aulas dele.' },
  makeup_schedule: { label: 'Agendar reposição', hint: 'Só nas aulas dele.' },
  lessons_move_own: { label: 'Mover as próprias aulas' },
  lessons_move_others: { label: 'Mover aulas de outros professores', hint: 'Só vale com "Ver a agenda de outros professores".' },
  lessons_cancel: { label: 'Cancelar aula', hint: 'Só as aulas dele.' },
  lessons_delete: { label: 'Apagar aulas' },
  slots_manage: { label: 'Criar e editar horários fixos', hint: 'Só os horários dele. Clicar no calendário para abrir ou mudar um horário.' },
  agenda_view_others: { label: 'Ver a agenda de outros professores', hint: 'Só para ver: os nomes dos alunos dele continuam só dos alunos que ele pode ver.' },
  own_payouts: { label: 'Ver o próprio histórico de repasses', hint: 'Recebidos e a receber, só os dele.', isNew: true },
  payouts_per_student: {
    label: 'Ver o repasse por aluno',
    hint: 'Mostra o valor de cada aluno. Com o percentual dele, dá para descobrir a mensalidade.',
    isNew: true,
  },
  payouts_view_others: {
    label: 'Ver repasses de outros professores',
    hint: 'Só o total de cada professor, a receber e pago. Não mostra alunos, valores por aluno nem a chave Pix.',
  },
  invoices_view: {
    label: 'Ver as mensalidades dos próprios alunos',
    hint: 'Mostra o valor de cada mensalidade e se está paga. Não permite dar baixa nem ver o que fica para a escola.',
  },
  teachers_manage: {
    label: 'Gerenciar professores',
    hint: 'Cadastra, edita e exclui professores e os instrumentos deles. Não mostra repasse nem chave Pix e não dá acesso ao app.',
  },
  catalog_manage: {
    label: 'Gerenciar instrumentos, salas e planos',
    hint: 'Cria, edita e exclui. Inclui os preços dos planos, que o professor passa a ver e a mudar.',
  },
  school_edit: {
    label: 'Editar dados da escola',
    hint: 'Nome, cidade, telefone e logo. CNPJ, chave Pix e repasse padrão continuam só com o administrador.',
  },
}
