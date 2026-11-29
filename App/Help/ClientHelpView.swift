import SwiftUI

struct ClientHelpView: View {
    let initialTopicID: String
    let requestID: UUID
    @State private var selection: String?
    @State private var query = ""
    @FocusState private var searchFocused: Bool
    @State private var columns = NavigationSplitViewVisibility.all
    @ScaledMetric(relativeTo: .body) private var articleBodySize = 15
    @ScaledMetric(relativeTo: .body) private var topicLabelSize = 14
    @ScaledMetric(relativeTo: .headline) private var sectionHeadingSize = 16

    init(initialTopicID: String, requestID: UUID) {
        self.initialTopicID = initialTopicID
        self.requestID = requestID
        _selection = State(initialValue: initialTopicID)
    }

    private var filtered: [ClientHelpTopic] { ClientHelpContent.topics.filter { $0.matches(query) } }
    private var selected: ClientHelpTopic? { filtered.first { $0.id == selection } ?? filtered.first }

    var body: some View {
        NavigationSplitView(columnVisibility: $columns) {
            VStack(alignment: .leading, spacing: 12) {
                TextField("Search help", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .focused($searchFocused)
                    .accessibilityLabel("Search Help")
                    .accessibilityIdentifier("clientHelpSearch")
                    .padding([.horizontal, .top], 12)
                List(filtered, selection: $selection) { topic in
                    Label {
                        Text(topic.title)
                            // Keep selected rows' native adaptive selection colors.
                            .foregroundStyle(selection == topic.id
                                ? AnyShapeStyle(HierarchicalShapeStyle.primary)
                                : AnyShapeStyle(Color.primary))
                    } icon: {
                        Image(systemName: topic.symbol)
                    }
                        .font(.system(size: topicLabelSize, weight: .bold))
                        .tag(topic.id)
                        .accessibilityIdentifier("clientHelpTopic-\(topic.id)")
                        .help(topic.title)
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
                .accessibilityLabel("Help topics")
            }
            .background(.background)
            .navigationSplitViewColumnWidth(min: 190, ideal: 280, max: 340)
        } detail: {
            if let topic = selected {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text(topic.title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                        Text(topic.summary).font(.system(size: articleBodySize)).foregroundStyle(Color.primary)
                        ForEach(topic.sections) { section in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(section.title).font(.system(size: sectionHeadingSize, weight: .semibold))
                                    .accessibilityAddTraits(.isHeader)
                                Text(section.text).font(.system(size: articleBodySize)).foregroundStyle(Color.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if !topic.links.isEmpty {
                            Divider()
                            Text("Official References").font(.system(size: sectionHeadingSize, weight: .semibold))
                                .accessibilityAddTraits(.isHeader)
                            ForEach(topic.links) { reference in
                                if let url = URL(string: reference.address) { Link(reference.title, destination: url) }
                            }
                        }
                    }
                    .textSelection(.enabled)
                    .frame(maxWidth: 760, alignment: .leading)
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .id(topic.id)
                .background(.background)
            } else {
                ContentUnavailableView.search(text: query)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar(removing: .sidebarToggle)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button(columns == .detailOnly ? "Show Help Topics" : "Hide Help Topics", systemImage: "sidebar.left") {
                    columns = columns == .detailOnly ? .all : .detailOnly
                }
                .labelStyle(.iconOnly)
                .help("Show or hide the Help topics sidebar")
                .accessibilityIdentifier("toggleHelpTopics")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("clientHelpGuide")
        .task(id: requestID) {
            columns = .all
            searchFocused = false
            // Let the restored native sidebar participate in layout before focus.
            await Task.yield()
            guard !Task.isCancelled else { return }
            searchFocused = true
        }
        .onChange(of: requestID) { _, _ in
            selection = initialTopicID
            query = ""
        }
        .onChange(of: query) { _, _ in
            if !filtered.contains(where: { $0.id == selection }) { selection = filtered.first?.id }
        }
    }
}
