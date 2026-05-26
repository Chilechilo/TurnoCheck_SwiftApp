//
//  ContentView.swift
//  CheckInApp
//
//  Created by Usuario on 05/05/26.
//

import SwiftUI
import Combine
import AVFoundation
import UIKit

final class AuthViewModel: ObservableObject {
    @Published var isAuthenticated: Bool = false
    @Published var username: String = ""

    func login(username: String, password: String) {
        // Simple demo auth: accept any non-empty credentials
        guard !username.isEmpty, !password.isEmpty else { return }
        self.username = username
        self.isAuthenticated = true
    }

    func logout() {
        self.isAuthenticated = false
        self.username = ""
    }
}

struct LoginView: View {
    @ObservedObject var auth: AuthViewModel
    @State private var user: String = ""
    @State private var pass: String = ""
    @State private var showValidation = false

    var body: some View {
        VStack(spacing: 16) {
            Text("Iniciar sesión")
                .font(.largeTitle)
                .bold()
            TextField("Usuario", text: $user)
                .textContentType(.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(12)
                .background(.thinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            SecureField("Contraseña", text: $pass)
                .textContentType(.password)
                .padding(12)
                .background(.thinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            Button {
                if user.isEmpty || pass.isEmpty {
                    showValidation = true
                } else {
                    auth.login(username: user, password: pass)
                }
            } label: {
                HStack { Image(systemName: "person.crop.circle.badge.checkmark"); Text("Iniciar sesión") }
            }
            .buttonStyle(.borderedProminent)

            if showValidation {
                Text("Ingresa usuario y contraseña")
                    .foregroundStyle(.red)
                    .font(.footnote)
            }
        }
        .padding()
    }
}

struct CheckRecord: Identifiable, Hashable {
    let id = UUID()
    let date: Date
    let type: RecordType

    enum RecordType: String { case entrada = "Entrada", salida = "Salida" }
}

struct WeekSummary: Identifiable, Hashable {
    let id = UUID()
    let weekStart: Date
    let days: [DaySummary]

    struct DaySummary: Identifiable, Hashable {
        let id = UUID()
        let date: Date
        let records: [CheckRecord]
    }
}

final class CheckInViewModel: ObservableObject {
    
    @Published var currentWeekStart: Date
    @Published var weeks: [WeekSummary] = []

    init(reference: Date = Date()) {
        self.currentWeekStart = Calendar.current.startOfWeek(for: reference)
        generateSampleData()
        loadWeek(containing: reference)
    }
    
    func registerCheck(with image: UIImage?, date: Date = Date()) {
        // Decide Entrada or Salida based on whether an Entrada exists today
        let cal = Calendar.current
        let hasEntradaToday = sampleRecords.contains { rec in
            rec.type == .entrada && cal.isDate(rec.date, inSameDayAs: date)
        }
        let type: CheckRecord.RecordType = hasEntradaToday ? .salida : .entrada
        let newRecord = CheckRecord(date: date, type: type)
        sampleRecords.append(newRecord)
        // Refresh current week (or the week containing the date)
        loadWeek(containing: date)
    }

    func loadWeek(containing date: Date) {
        let start = Calendar.current.startOfWeek(for: date)
        currentWeekStart = start
        let days = (0..<7).map { offset -> WeekSummary.DaySummary in
            let dayDate = Calendar.current.date(byAdding: .day, value: offset, to: start)!
            let records = sampleRecords.filter { Calendar.current.isDate($0.date, inSameDayAs: dayDate) }
            return WeekSummary.DaySummary(date: dayDate, records: records)
        }
        weeks = [WeekSummary(weekStart: start, days: days)]
    }

    // MARK: - Sample Data
    private var sampleRecords: [CheckRecord] = []

    private func generateSampleData() {
        // Crea datos de ejemplo para las últimas 4 semanas
        let cal = Calendar.current
        let now = Date()
        let starts = (0..<28).compactMap { cal.date(byAdding: .day, value: -$0, to: now) }
        sampleRecords = starts.flatMap { day -> [CheckRecord] in
            // 60% de probabilidad de tener registros ese día
            if Int.random(in: 0..<10) < 4 { return [] }
            let entrada = cal.date(bySettingHour: Int.random(in: 7...10), minute: Int.random(in: 0...59), second: 0, of: day)!
            let salida = cal.date(bySettingHour: Int.random(in: 16...20), minute: Int.random(in: 0...59), second: 0, of: day)!
            return [
                CheckRecord(date: entrada, type: .entrada),
                CheckRecord(date: salida, type: .salida)
            ]
        }
    }

    func goToPreviousWeek() {
        if let prev = Calendar.current.date(byAdding: .day, value: -7, to: currentWeekStart) {
            loadWeek(containing: prev)
        }
    }

    func goToNextWeek() {
        if let next = Calendar.current.date(byAdding: .day, value: 7, to: currentWeekStart) {
            loadWeek(containing: next)
        }
    }
}

struct CheckRecordView: View {
    @StateObject private var vm = CheckInViewModel()

    @State private var showingCamera = false
    @State private var cameraAuthorized = false
    @State private var lastCapturedImage: UIImage? = nil
    @State private var cameraUnavailable = false

    private var cameraButtonDisabled: Bool {
        if cameraUnavailable { return true }
        // If device has no camera, disable
        if !UIImagePickerController.isSourceTypeAvailable(.camera) { return true }
        // If not authorized yet, allow tap to request, but keep enabled
        return false
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                List {
                    ForEach(vm.weeks.first?.days ?? []) { day in
                        Section(header: Text(formatDayHeader(day.date))) {
                            if day.records.isEmpty {
                                Text("Sin registros")
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(day.records) { record in
                                    HStack {
                                        Label(record.type.rawValue, systemImage: record.type == .entrada ? "arrow.down.left" : "arrow.up.right")
                                        Spacer()
                                        Text(formatTime(record.date))
                                            .monospacedDigit()
                                            .foregroundStyle(record.type == .entrada ? .green : .red)
                                    }
                                    .accessibilityLabel("\(record.type.rawValue) a las \(formatTime(record.date))")
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
            .navigationTitle(weekTitle(vm.currentWeekStart))
            .toolbar { toolbar }
            .onAppear {
                // Check camera availability and authorization
                cameraUnavailable = !UIImagePickerController.isSourceTypeAvailable(.camera)
                let status = AVCaptureDevice.authorizationStatus(for: .video)
                switch status {
                case .authorized:
                    cameraAuthorized = true
                case .notDetermined:
                    cameraAuthorized = false
                case .denied, .restricted:
                    cameraAuthorized = false
                @unknown default:
                    cameraAuthorized = false
                }
            }
            .sheet(isPresented: $showingCamera) {
                UIKitImagePicker { image in
                    self.lastCapturedImage = image
                    // Register a check on capture
                    vm.registerCheck(with: image, date: Date())
                }
            }
        }
    }

    private var header: some View {
        HStack {
            Button(action: vm.goToPreviousWeek) {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(.bordered)

            Spacer()
            Text(weekTitle(vm.currentWeekStart))
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Spacer()

            Button {
                if cameraAuthorized {
                    showingCamera = true
                } else {
                    AVCaptureDevice.requestAccess(for: .video) { granted in
                        DispatchQueue.main.async {
                            self.cameraAuthorized = granted
                            if granted {
                                self.showingCamera = true
                            }
                        }
                    }
                }
            } label: {
                Image(systemName: "camera")
            }
            .accessibilityLabel(cameraButtonDisabled ? "Cámara no disponible o sin permisos" : "Tomar fotografía para registrar")
            .buttonStyle(.borderedProminent)
            .disabled(cameraButtonDisabled)

            Button(action: vm.goToNextWeek) {
                Image(systemName: "chevron.right")
            }
            .buttonStyle(.bordered)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.thinMaterial)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu("Opciones") {
                Button("Esta semana") { vm.loadWeek(containing: Date()) }
            }
        }
    }

    // MARK: - Formatting helpers
    private func weekTitle(_ weekStart: Date) -> String {
        let cal = Calendar.current
        let end = cal.date(byAdding: .day, value: 6, to: weekStart)!
        let df = DateFormatter()
        df.locale = Locale.current
        df.dateFormat = "d MMM"
        return "Semana del \(df.string(from: weekStart)) al \(df.string(from: end))"
    }

    private func formatDayHeader(_ date: Date) -> String {
        let df = DateFormatter()
        df.locale = Locale.current
        df.dateFormat = "EEEE d MMMM"
        return df.string(from: date).capitalized
    }

    private func formatTime(_ date: Date) -> String {
        let df = DateFormatter()
        df.locale = Locale.current
        df.dateFormat = "HH:mm"
        return df.string(from: date)
    }
}

struct UIKitImagePicker: UIViewControllerRepresentable {
    var onImagePicked: (UIImage) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: UIKitImagePicker
        init(parent: UIKitImagePicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImagePicked(image)
            }
            picker.presentingViewController?.dismiss(animated: true)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.presentingViewController?.dismiss(animated: true)
        }
    }
}

extension Calendar {
    func startOfWeek(for date: Date) -> Date {
        var cal = self
        cal.firstWeekday = 2 // Lunes
        let comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return cal.date(from: comps) ?? startOfDay(for: date)
    }
}

#Preview {
    CheckRecordView()
}
