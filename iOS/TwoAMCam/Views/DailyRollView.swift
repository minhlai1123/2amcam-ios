import SwiftUI

struct DailyRollView: View {
    @ObservedObject private var store = PhotoStore.shared
    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 2)]

    var body: some View {
        NavigationView {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    ForEach(store.sortedDayKeys, id: \.self) { day in
                        Section {
                            LazyVGrid(columns: columns, spacing: 2) {
                                ForEach(store.rollsByDay[day] ?? [], id: \.self) { url in
                                    RollThumbnail(url: url)
                                }
                            }
                        } header: {
                            Text(day)
                                .font(.headline)
                                .foregroundColor(.white)
                                .padding(.horizontal)
                        }
                    }
                }
                .padding(.top)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("Daily Rolls")
            .onAppear { store.reload() }
        }
        .preferredColorScheme(.dark)
    }
}

private struct RollThumbnail: View {
    let url: URL

    var body: some View {
        if let data = try? Data(contentsOf: url), let uiImage = UIImage(data: data) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(width: 100, height: 100)
                .clipped()
        } else {
            Color.gray.opacity(0.2).frame(width: 100, height: 100)
        }
    }
}
