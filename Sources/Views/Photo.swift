import SwiftUI

struct Photo: View {
    let image: CGImage
    var body: some View {
        Image(decorative: image, scale: 1).resizable().interpolation(.high).scaledToFit()
            .background(.white).clipShape(RoundedRectangle(cornerRadius: 5))
            .padding(10).padding(.bottom, 5)
            .background(.white, in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(.black.opacity(0.07)))
            .shadow(color: .black.opacity(0.12), radius: 17, y: 10)
            .shadow(color: .black.opacity(0.07), radius: 3, y: 2)
    }
}
struct Flying: View {
    let flight: Flight
    let width: CGFloat
    @State var away = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let sign: CGFloat = flight.keep ? 1 : -1
        Photo(image: flight.image)
            .rotationEffect(.degrees(away && !reduce ? sign * 19 : flight.start.width / 28))
            .offset(away && !reduce ? CGSize(width: sign * width, height: -85) : flight.start)
            .opacity(away ? 0 : 1)
            .onAppear { withAnimation(.easeIn(duration: reduce ? 0.12 : Flight.duration)) { away = true } }
    }
}
