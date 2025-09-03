import SwiftUI

struct ContentView: View {
    let colors: [(color: Color, name: String, rgb: (r: Int, g: Int, b: Int))] = [
        (.red, "Red", (255, 0, 0)),
        (.green, "Green", (0, 255, 0)),
        (.blue, "Blue", (0, 0, 255)),
        (.white, "White", (255, 255, 255)),
        (.purple, "Violet", (128, 0, 128)),
        (.orange, "Orange", (255, 165, 0))
    ]
    
    let columns = [
        GridItem(.flexible()),
        GridItem(.flexible())
    ]
    
    @State private var pressedIndex: Int? = nil
    @State private var isOn: Bool = false
    @State private var lightLevel: Float = 1.0 // Changed to Float (0…1)
    @State private var selectedRGB: (r: Int, g: Int, b: Int) = (0, 0, 0)
    
    let serverIP = "192.168.100.186"
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                
                // MARK: - Grid of color buttons (shown only if isOn)
                if isOn {
                    ScrollView {
                        VStack(spacing: 20) {
                            LazyVGrid(columns: columns, spacing: 10) {
                                ForEach(0..<colors.count, id: \.self) { index in
                                    Button(action: {
                                        selectedRGB = colors[index].rgb
                                        sendColorRequest(rgb: colors[index].rgb, lightLevel: lightLevel)
                                    }) {
                                        colors[index].color
                                            .frame(width: (geometry.size.width - 30)/2,
                                                   height: (geometry.size.width - 30)/2)
                                            .cornerRadius(10)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10)
                                                    .stroke(selectedRGB == colors[index].rgb ? Color.yellow : Color.clear, lineWidth: 4)
                                            )
                                            .scaleEffect(pressedIndex == index ? 0.9 : 1.0)
                                    }
                                    .simultaneousGesture(
                                        DragGesture(minimumDistance: 0)
                                            .onChanged { _ in pressedIndex = index }
                                            .onEnded { _ in pressedIndex = nil }
                                    )
                                    .animation(.spring(response: 0.3, dampingFraction: 0.5), value: pressedIndex)
                                }
                            }
                            .padding(.horizontal, 10)
                            
                            // MARK: - Light level slider (0…1)
                            VStack {
                                Text(String(format: "Light Level: %.2f", lightLevel))
                                    .fontWeight(.semibold)
                                Slider(value: $lightLevel, in: 0...1, step: 0.01) { _ in
                                    // Update current color with new light level
                                    sendColorRequest(rgb: selectedRGB, lightLevel: lightLevel)
                                }
                                .accentColor(.yellow)
                                .padding(.horizontal, 20)
                            }
                        }
                        .padding(.top, geometry.safeAreaInsets.top + 70)
                    }
                }
                
                // MARK: - On/Off button overlay
                Button(action: {
                    if isOn {
                        sendOnOffRequest(turnOn: false)
                    } else {
                        sendOnOffRequest(turnOn: true)
                    }
                }) {
                    Text(isOn ? "ON" : "OFF")
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding()
                        .background(isOn ? Color.green : Color.red)
                        .cornerRadius(12)
                        .shadow(radius: 5)
                        .scaleEffect(isOn ? 1.1 : 1.0)
                        .rotationEffect(.degrees(isOn ? 10 : 0))
                        .animation(.spring(response: 0.4, dampingFraction: 0.6), value: isOn)
                }
                .padding(.top, geometry.safeAreaInsets.top + 10)
                .padding(.leading, 10)
                .zIndex(1)
            }
            .edgesIgnoringSafeArea(.all)
        }
        .onAppear {
            fetchCheckState()
        }
    }
    
    // MARK: - Fetch current light state
    func fetchCheckState() {
        guard let url = URL(string: "http://\(serverIP)/CheckState") else { return }
        
        URLSession.shared.dataTask(with: url) { data, response, error in
            if let error = error {
                print("CheckState request error: \(error)")
                return
            }
            
            guard let data = data else { return }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
                   let current = json["current"] as? [String: Any],
                   let rgbArray = current["rgb"] as? [Int],
                   let lightLevel = current["light_level"] as? Double,
                   let isOn = json["is_on"] as? Bool {
                    
                    DispatchQueue.main.async {
                        self.isOn = isOn
                        self.selectedRGB = (r: rgbArray[0], g: rgbArray[1], b: rgbArray[2])
                        self.lightLevel = Float(lightLevel) // 0…1 float
                    }
                }
            } catch {
                print("JSON parsing error: \(error)")
            }
        }.resume()
    }
    
    // MARK: - Send RGB color + light level
    func sendColorRequest(rgb: (r: Int, g: Int, b: Int), lightLevel: Float) {
        let r = max(0, min(255, rgb.r))
        let g = max(0, min(255, rgb.g))
        let b = max(0, min(255, rgb.b))
        let urlString = "http://\(serverIP)/set?r=\(r)&g=\(g)&b=\(b)&light_level=\(lightLevel)"
        
        guard let url = URL(string: urlString) else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        
        URLSession.shared.dataTask(with: request) { _, response, error in
            if let error = error {
                print("Error sending request: \(error)")
                return
            }
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 201 {
                print("Color request sent successfully")
            }
        }.resume()
    }
    
    // MARK: - Send On/Off request
    func sendOnOffRequest(turnOn: Bool) {
        let urlString = "http://\(serverIP)/\(turnOn ? "On" : "Off")"
        guard let url = URL(string: urlString) else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        
        URLSession.shared.dataTask(with: request) { _, response, error in
            if let error = error {
                print("Error sending On/Off request: \(error)")
                return
            }
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 201 {
                DispatchQueue.main.async {
                    self.isOn = turnOn
                    if turnOn {
                        sendColorRequest(rgb: selectedRGB, lightLevel: lightLevel)
                    }
                }
            }
        }.resume()
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
