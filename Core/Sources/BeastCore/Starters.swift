import Foundation

/// 0.7: the ready-made starter lists (invented). Each opens in the list page as a draft, to be changed and saved.
public enum Starters {
    public static let all: [ListDraft] = [
        ListDraft(name: "Morning attack", items: [
            .init("Make the bed", 3), .init("Glass of water", 2), .init("Stretch", 8),
            .init("Shower", 10), .init("Plan the day", 7)]),
        ListDraft(name: "Kitchen reset", items: [
            .init("Clear the counters", 5), .init("Load the dishwasher", 6), .init("Wipe the stove", 5),
            .init("Wipe the table", 3), .init("Sweep the floor", 5), .init("Take out the bins", 4)]),
        ListDraft(name: "Desk clear-out", items: [
            .init("Bin the loose paper", 5), .init("Sort the post", 8), .init("Empty the cups", 3),
            .init("Wipe the desk", 4)]),
        ListDraft(name: "Deep work warm-up", items: [
            .init("Phone away", 1), .init("Close every tab", 2), .init("Write today's one goal", 3),
            .init("Open only what you need", 2), .init("Focus block", 25)]),
        ListDraft(name: "Before a trip", items: [
            .init("Passport and tickets", 5), .init("Chargers and cables", 5), .init("Pack clothes", 20),
            .init("Toiletries", 8), .init("Water the plants", 5), .init("Lights and windows", 5), .init("Lock up", 2)]),
        ListDraft(name: "Evening shutdown", items: [
            .init("Write tomorrow's top three", 5), .init("Clear the inbox", 10), .init("Tidy the desk", 5),
            .init("Lay out tomorrow's clothes", 5), .init("Screens off", 1)]),
    ]
}
