import SwiftUI

struct RootView: View {
    @StateObject private var auth = AuthViewModel()

    var body: some View {
        Group {
            if auth.isAuthenticated {
                CheckRecordView()
                    .transition(.opacity)
            } else {
                LoginView(auth: auth)
                    .transition(.opacity)
            }
        }
        .animation(.default, value: auth.isAuthenticated)
    }
}

#Preview {
    RootView()
}
