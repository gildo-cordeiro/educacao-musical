package br.com.escolamusica.api.shared.security

enum class Permission(val key: String, val group: String, val defaultForTeacher: Boolean, val available: Boolean) {
    STUDENTS_VIEW_OWN("students_view_own", "students", true, true),
    STUDENTS_VIEW_OTHERS("students_view_others", "students", false, false),
    STUDENTS_MANAGE("students_manage", "students", false, false),
    GUARDIAN_CPF_VIEW("guardian_cpf_view", "students", false, false),
    STUDENTS_DELETE("students_delete", "students", false, false),

    ENROLLMENTS_VIEW_OWN("enrollments_view_own", "enrollments", true, true),
    ENROLLMENT_FEE_VIEW("enrollment_fee_view", "enrollments", false, false),
    ENROLLMENTS_MANAGE("enrollments_manage", "enrollments", false, false),
    ENROLLMENTS_END_DELETE("enrollments_end_delete", "enrollments", false, false),

    TRIAL_RESULT("trial_result", "leads", true, true),
    LEADS_MANAGE("leads_manage", "leads", false, false),

    ATTENDANCE_RECORD("attendance_record", "lessons", true, true),
    MAKEUP_SCHEDULE("makeup_schedule", "lessons", true, true),
    LESSONS_MOVE_OWN("lessons_move_own", "lessons", true, true),
    LESSONS_MOVE_OTHERS("lessons_move_others", "lessons", false, false),
    LESSONS_CANCEL("lessons_cancel", "lessons", false, false),
    LESSONS_DELETE("lessons_delete", "lessons", false, false),
    SLOTS_MANAGE("slots_manage", "lessons", false, false),
    AGENDA_VIEW_OTHERS("agenda_view_others", "lessons", false, false),

    OWN_PAYOUTS("own_payouts", "finance", true, true),
    PAYOUTS_PER_STUDENT("payouts_per_student", "finance", false, true),
    PAYOUTS_VIEW_OTHERS("payouts_view_others", "finance", false, false),
    INVOICES_VIEW("invoices_view", "finance", false, false),

    TEACHERS_MANAGE("teachers_manage", "school", false, false),
    CATALOG_MANAGE("catalog_manage", "school", false, false),
    SCHOOL_EDIT("school_edit", "school", false, false),
    ;

    companion object {
        fun parse(key: String): Permission? = entries.firstOrNull { it.key == key }
    }
}
