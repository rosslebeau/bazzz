import SwiftUI

struct DayNavigationView: View {
    @Bindable var viewModel: TimelineViewModel
    @State private var showDatePicker = false

    var body: some View {
        HStack {
            Button {
                viewModel.navigateBackward()
            } label: {
                Image(systemName: "chevron.left")
            }

            Spacer()

            Button {
                showDatePicker = true
            } label: {
                Text(viewModel.dateTitle)
                    .font(.headline)
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                viewModel.navigateForward()
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(!viewModel.canNavigateForward)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .sheet(isPresented: $showDatePicker) {
            datePickerSheet
        }
    }

    private var datePickerSheet: some View {
        NavigationStack {
            DatePicker(
                "Select Date",
                selection: .init(
                    get: { viewModel.selectedDate },
                    set: { viewModel.jumpToDate($0) }
                ),
                in: ...Date.now,
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .padding()
            .navigationTitle("Jump to Date")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showDatePicker = false }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
