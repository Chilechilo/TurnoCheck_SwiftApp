import SwiftUI
import MapKit
import Combine

struct HomeView: View {
    
    @StateObject private var auth = AuthViewModel()
    
    @State private var isCheckedIn = false
    @State private var checkInTime: String = "--:--"
    @State private var checkOutTime: String = "--:--"
    
    @State private var region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 19.4326, longitude: -99.1332), span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01))
    @State private var userLocation: CLLocationCoordinate2D?
    @State private var showCamera = false
    @State private var capturedImage: UIImage?

    // Configuración de geocerca (ejemplo): centro del trabajo y radio en metros
    @State private var workplaceCenter = CLLocationCoordinate2D(latitude: 19.4326, longitude: -99.1332)
    @State private var workplaceRadius: CLLocationDistance = 200

    @StateObject private var locationManager = LocationManager()
    
    var body: some View {
        TabView {
            NavigationStack {
                homeContent
                    .navigationTitle("Asistencia")
                    .background(Color(.systemGroupedBackground))
            }
            .tabItem {
                Label("Inicio", systemImage: "house.fill")
            }

            NavigationStack {
                CheckRecordView()
                    .navigationTitle("Registros")
                    .background(Color(.systemGroupedBackground))
            }
            .tabItem {
                Label("Registros", systemImage: "list.bullet.rectangle")
            }
            
            NavigationStack {
                AccountView(auth: auth)
                    .background(Color(.systemGroupedBackground))
            }
            .tabItem {
                Label("Cuenta", systemImage: "person.crop.circle")
            }
        }
    }
    
    private var homeContent: some View {
        VStack(spacing: 24) {
            mapSection
            statusCard
            actionButtons
            photoCaptureSection
            Spacer()
        }
        .onReceive(locationManager.$authorizationStatus) { status in
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                locationManager.startUpdatingLocation()
            }
        }
        .onReceive(locationManager.$lastLocation) { location in
            guard let location else { return }
            userLocation = location.coordinate
            withAnimation {
                region.center = location.coordinate
            }
        }
        .task {
            await locationManager.requestAuthorization()
        }
        .padding()
    }
    
    private var mapSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Map(position: .constant(.region(region))) {
                // Círculo de geocerca
                MapCircle(center: workplaceCenter, radius: workplaceRadius)
                    .foregroundStyle(.blue.opacity(0.2))
                    .stroke(.blue, lineWidth: 2)

                // Pin de ubicación actual si existe
                if let userLocation {
                    Annotation("Tú", coordinate: userLocation) {
                        ZStack {
                            Circle().fill(.white).frame(width: 18, height: 18)
                            Circle().fill(.blue).frame(width: 12, height: 12)
                        }
                        .shadow(radius: 2)
                    }
                }
            }
            .frame(height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 16))

            HStack {
                Image(systemName: isInsideGeofence ? "location.circle.fill" : "location.slash")
                    .foregroundStyle(isInsideGeofence ? .green : .red)
                Text(isInsideGeofence ? "Dentro del área permitida" : "Fuera del área permitida")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Editar área") {
                    // Aquí podrías abrir una pantalla para configurar centro/radio por usuario
                }
                .font(.caption)
            }
        }
    }
    
    private var isInsideGeofence: Bool {
        guard let userLocation else { return false }
        let user = CLLocation(latitude: userLocation.latitude, longitude: userLocation.longitude)
        let center = CLLocation(latitude: workplaceCenter.latitude, longitude: workplaceCenter.longitude)
        let distance = user.distance(from: center)
        return distance <= workplaceRadius
    }
    
    private var statusCard: some View {
        VStack(spacing: 16) {
            Image(systemName: isCheckedIn ? "checkmark.circle.fill" : "clock.fill")
                .font(.system(size: 48))
                .foregroundStyle(isCheckedIn ? .green : .orange)
            
            Text(isCheckedIn ? "Jornada iniciada" : "Sin registrar entrada")
                .font(.title3)
                .fontWeight(.bold)
            
            HStack {
                VStack {
                    Text("Entrada")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(checkInTime)
                        .font(.headline)
                }
                
                Spacer()
                
                VStack {
                    Text("Salida")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(checkOutTime)
                        .font(.headline)
                }
            }
            .padding(.horizontal)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(radius: 4, y: 2)
    }
    
    private var actionButtons: some View {
        HStack(spacing: 16) {
            Button {
                registerCheckIn()
            } label: {
                Label("Entrada", systemImage: "arrow.right.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isCheckedIn)
            
            Button {
                registerCheckOut()
            } label: {
                Label("Salida", systemImage: "arrow.left.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(!isCheckedIn)
        }
    }
    
    private var photoCaptureSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Registro fotográfico")
                .font(.headline)

            if let capturedImage {
                Image(uiImage: capturedImage)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 140)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }

            Button {
                showCamera = true
            } label: {
                Label("Tomar foto", systemImage: "camera.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!isInsideGeofence)
            .sheet(isPresented: $showCamera) {
                ImagePicker(sourceType: .camera) { image in
                    capturedImage = image
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    private func registerCheckIn() {
        checkInTime = currentTime
        checkOutTime = "--:--"
        isCheckedIn = true
    }
    
    private func registerCheckOut() {
        checkOutTime = currentTime
        isCheckedIn = false
    }
    
    private var currentDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        formatter.locale = Locale(identifier: "es_MX")
        return formatter.string(from: Date())
    }
    
    private var currentTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.locale = Locale(identifier: "es_MX")
        return formatter.string(from: Date())
    }
}

struct AccountView: View {
    @ObservedObject var auth: AuthViewModel

    var body: some View {
        NavigationStack {
            Group {
                if auth.isAuthenticated {
                    VStack(spacing: 16) {
                        Image(systemName: "person.crop.circle.fill")
                            .resizable()
                            .frame(width: 80, height: 80)
                            .foregroundStyle(.tint)
                        Text(auth.username.isEmpty ? "Usuario" : auth.username)
                            .font(.title2)
                            .bold()
                        Button("Cerrar sesión") { auth.logout() }
                            .buttonStyle(.bordered)
                            .tint(.red)
                        Spacer()
                    }
                    .padding()
                } else {
                    LoginView(auth: auth)
                }
            }
            .navigationTitle("Cuenta")
        }
    }
}

struct ActivityRow: View {
    let icon: String
    let title: String
    let time: String
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.blue)
            
            VStack(alignment: .leading) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(time)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

import CoreLocation

final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var lastLocation: CLLocation?

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 5
    }

    func requestAuthorization() async {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else {
            authorizationStatus = manager.authorizationStatus
        }
    }

    func startUpdatingLocation() {
        manager.startUpdatingLocation()
    }

    func stopUpdatingLocation() {
        manager.stopUpdatingLocation()
    }

    // MARK: - CLLocationManagerDelegate
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if authorizationStatus == .authorizedAlways || authorizationStatus == .authorizedWhenInUse {
            startUpdatingLocation()
        } else {
            stopUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        lastLocation = locations.last
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error.localizedDescription)")
    }
}

struct ImagePicker: UIViewControllerRepresentable {
    enum SourceType {
        case camera
    }

    var sourceType: SourceType
    var onImagePicked: (UIImage) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: ImagePicker
        init(_ parent: ImagePicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImagePicked(image)
            }
            picker.dismiss(animated: true)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
}

#Preview {
    HomeView()
}
