import SwiftUI

@main
struct MiniMapApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "map.fill")
                .font(.system(size: 55))
                .foregroundColor(.blue)

            Text("Mini Map")
                .font(.largeTitle)
                .bold()

            Text("CMF Watch Pro 2")
                .font(.title3)

            Text("iPhone companion app")
                .foregroundColor(.secondary)

            Text("Bluetooth bridge ready for setup")
                .padding()
                .background(Color.blue.opacity(0.1))
                .cornerRadius(12)
        }
        .padding()
    }
}