import type { ApiClient } from '../api/apiClient'

export interface Guardian {
  id: number
  name: string
  phone: string | null
  cpf: string | null
}

export interface Student {
  id: number
  name: string
  birthDate: string | null
  phone: string | null
  instagram: string | null
  specialNeeds: string | null
  active: boolean
  guardian: Guardian | null
}

export interface SaveStudent {
  name: string
  birthDate: string | null
  phone: string | null
  instagram: string | null
  specialNeeds: string | null
  active: boolean
  guardian: { name: string; phone: string | null; cpf: string | null } | null
}

export interface StudentLesson {
  lessonId: number
  date: string
  startTime: string
  lessonStatus: 'scheduled' | 'held' | 'cancelled' | 'makeup'
  report: string | null
  teacherName: string
  attendance: 'present' | 'absent' | 'absent_makeup' | null
  note: string | null
}

export class StudentsGateway {
  constructor(private readonly api: ApiClient) {}

  async list(): Promise<Student[]> {
    const response = await this.api.get<{ students: Student[] }>('/students')
    return response.students
  }

  get(id: number): Promise<Student> {
    return this.api.get(`/students/${id}`)
  }

  async lessons(id: number): Promise<StudentLesson[]> {
    const response = await this.api.get<{ lessons: StudentLesson[] }>(`/students/${id}/lessons`)
    return response.lessons
  }

  create(student: SaveStudent): Promise<{ id: number }> {
    return this.api.post('/students', student)
  }

  update(id: number, student: SaveStudent): Promise<{ id: number }> {
    return this.api.put(`/students/${id}`, student)
  }

  remove(id: number): Promise<void> {
    return this.api.delete(`/students/${id}`)
  }
}

export function filterStudents(students: Student[], search: string, showInactive: boolean): Student[] {
  const term = plain(search.trim())
  return students.filter(
    (student) => (showInactive || student.active) && (term === '' || plain(student.name).includes(term)),
  )
}

function plain(text: string): string {
  return text.normalize('NFD').replace(/\p{Diacritic}/gu, '').toLowerCase()
}
