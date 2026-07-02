import SwiftUI

struct JobsView: View {
    @State private var jobs: [Job] = []
    @State private var loading = true
    var body: some View {
        Group {
            if loading { LoadingView() }
            else if jobs.isEmpty { EmptyBox(icon: "💼", title: "Вакансий нет") }
            else {
                List(jobs) { j in
                    NavigationLink { JobDetailView(jobId: j.id) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(j.title ?? "—").font(.headline)
                            if let s = salary(j.salaryFrom, j.salaryTo) { Text(s).foregroundColor(Brand.accent).bold() }
                            HStack(spacing: 8) {
                                if let sh = j.shop { Text(sh).font(.caption).foregroundColor(.secondary) }
                                if let sc = j.schedule { Text("· \(sc)").font(.caption).foregroundColor(.secondary) }
                            }
                        }.padding(.vertical, 4)
                    }
                }
            }
        }
        .navigationTitle("Вакансии").navigationBarTitleDisplayMode(.inline)
        .task { do { jobs = try await API.shared.list("api/v1/jobs") } catch {}; loading = false }
    }
}

func salary(_ from: Double?, _ to: Double?) -> String? {
    switch (from, to) {
    case let (f?, t?): return "\(Int(f))–\(Int(t)) ₽"
    case let (f?, nil): return "от \(Int(f)) ₽"
    case let (nil, t?): return "до \(Int(t)) ₽"
    default: return nil
    }
}

// Человекочитаемые подписи вакансии (паритет с Android).
// Сервер: employment_type enum('full','part','project'), experience enum('none','1year','3years','5years').
// Раньше показывали сырое значение ("none"/"full") — теперь переводим; неизвестное/пустое прячем.
func employmentLabel(_ v: String?) -> String? {
    switch v?.trimmingCharacters(in: .whitespaces).lowercased() {
    case "full":    return "Полная занятость"
    case "part":    return "Частичная занятость"
    case "project": return "Проектная работа"
    case nil, "", "none": return nil
    default: return v
    }
}

func experienceLabel(_ v: String?) -> String? {
    switch v?.trimmingCharacters(in: .whitespaces).lowercased() {
    case "none":   return "Без опыта"
    case "1year":  return "Опыт от 1 года"
    case "3years": return "Опыт от 3 лет"
    case "5years": return "Опыт от 5 лет"
    case nil, "":  return nil
    default: return v
    }
}

struct JobDetailView: View {
    let jobId: Int
    @State private var job: JobDetail?
    @State private var loading = true
    @State private var applied = false
    @State private var applying = false
    var body: some View {
        Group {
            if loading { LoadingView() }
            else if let j = job {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(j.title ?? "—").font(.title2).bold()
                        if let s = salary(j.salaryFrom, j.salaryTo) { Text(s).font(.title3).foregroundColor(Brand.accent).bold() }
                        infoRow("Заведение", j.shop); infoRow("График", j.schedule)
                        infoRow("Занятость", employmentLabel(j.employmentType)); infoRow("Опыт", experienceLabel(j.experience)); infoRow("Адрес", j.shopAddress)
                        if let d = j.description, !d.isEmpty { Text("Описание").font(.headline); Text(d).foregroundColor(.secondary) }
                        if let r = j.requirements, !r.isEmpty { Text("Требования").font(.headline); Text(r).foregroundColor(.secondary) }
                    }.padding()
                }
                .safeAreaInset(edge: .bottom) {
                    Button(action: apply) {
                        Text(applied ? "Отклик отправлен ✓" : "Откликнуться").bold().frame(maxWidth: .infinity).padding()
                            .background(applied ? Brand.green : Brand.accent).foregroundColor(.white).clipShape(RoundedRectangle(cornerRadius: 14))
                    }.disabled(applied || applying).padding().background(.bar)
                }
            } else { EmptyBox(icon: "💼", title: "Вакансия не найдена") }
        }
        .navigationTitle("Вакансия").navigationBarTitleDisplayMode(.inline)
        .task { do { job = try await API.shared.get("api/v1/jobs/\(jobId)") } catch {}; loading = false }
    }
    @ViewBuilder private func infoRow(_ k: String, _ v: String?) -> some View {
        if let v = v, !v.isEmpty { HStack { Text(k).foregroundColor(.secondary); Spacer(); Text(v) } }
    }
    private func apply() {
        applying = true
        Task { try? await API.shared.postVoid("api/v1/jobs/\(jobId)/apply"); await MainActor.run { applied = true; applying = false } }
    }
}
