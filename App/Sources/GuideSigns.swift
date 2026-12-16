import SwiftUI
import BeastCore

// "Signs in this app": every mark and colour that means something, drawn with the real symbol and colour.

struct GuideSign<Sign: View>: View {
    let meaning: String
    @ViewBuilder var sign: Sign
    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            sign.frame(width: 84, alignment: .leading).allowsHitTesting(false)
            Text(meaning).font(.subheadline).foregroundStyle(Look.text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

struct GuideSigns: View {
    private let teeth = StrokeStyle(lineWidth: 7, dash: [3.2, 3.2])

    private func block(_ color: Color) -> some View { RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 14, height: 8) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            card("Signs in this app", symbol: "signpost.right.fill", tint: Look.orange, ink: Look.soot) {
                Text("Only the marks below carry a meaning. Everything else is colour for the eye.").font(.subheadline).foregroundStyle(Look.soft)
            }
            card("The clock", symbol: "clock.fill", tint: Look.rust) {
                GuideSign(meaning: "The row of teeth under the time: time left on the task. The teeth go dark from the right as time runs out.") {
                    HStack(spacing: 2) {
                        ForEach(0..<6, id: \.self) { i in Tooth().fill(i < 4 ? Look.orange : Look.fur.opacity(0.3)).frame(width: 7, height: 18) }
                    }.padding(4)
                }
                GuideSign(meaning: "AirPods: they are on and listening. Nod twice and the task is ticked as done.") {
                    Image(systemName: "airpods").font(.system(size: 22, weight: .bold)).foregroundStyle(Look.soft)
                }
                GuideSign(meaning: "Red clock with a plus: the task is over its time. This red means nothing else.") {
                    Text("+02:15").font(Look.heavy(24)).monospacedDigit().foregroundStyle(Look.over)
                }
                GuideSign(meaning: "The row of blocks above the clock: one block per task. Moss is done, plum is skipped, orange is the one that is on, dim grey is still to come. Red: the task that is on is over its time.") {
                    HStack(spacing: 3) { block(Look.moss); block(Look.skipped); block(Look.orange); block(Look.fur.opacity(0.45)) }
                }
            }
            card("Tasks", symbol: "checkmark.circle.fill", tint: Look.moss) {
                GuideSign(meaning: "Tick on moss green: the task is done.") { IconSquare(symbol: "checkmark", fill: Look.moss, ink: Paint.of(2).ink, side: 28) }
                GuideSign(meaning: "Forward arrow on plum: the task was skipped.") { IconSquare(symbol: "forward.end.fill", fill: Look.skipped, ink: Look.skippedInk, side: 28) }
                GuideSign(meaning: "Bin: takes this task off the list. It is in the minutes menu of each task.") {
                    Image(systemName: "trash").font(.system(size: 20, weight: .bold)).foregroundStyle(Look.maroon)
                }
                GuideSign(meaning: "Three lines: drag to move.") {
                    Image(systemName: "line.3.horizontal").font(.system(size: 18, weight: .bold)).foregroundStyle(Look.soft)
                }
                GuideSign(meaning: "The tortoise: the Beast Mode took longer than planned. The hare: it was quicker.") {
                    HStack(spacing: 6) {
                        IconSquare(symbol: "tortoise.fill", fill: Paint.of(4).fill, ink: Paint.of(4).ink, side: 28)
                        IconSquare(symbol: "hare.fill", fill: Paint.of(5).fill, ink: Paint.of(5).ink, side: 28)
                    }
                }
            }
            card("After and while it runs", symbol: "mic.fill", tint: Paint.of(5).fill) {
                GuideSign(meaning: "Camera with Photo: this Beast Mode has a proof photo.") {
                    Label("Photo", systemImage: "camera.fill").font(.caption.weight(.heavy)).foregroundStyle(Paint.of(5).ink)
                        .padding(.horizontal, 6).padding(.vertical, 3).background(Paint.of(5).fill, in: RoundedRectangle(cornerRadius: 6))
                }
                GuideSign(meaning: "Music note line, on the run screen or the front page: the list's Spotify music did not start, play on or stop. Play music tries again.") {
                    Image(systemName: "music.note.list").font(.system(size: 20, weight: .bold)).foregroundStyle(Look.text)
                }
                GuideSign(meaning: "Headphones with a song and artist on the run screen: what this list's Spotify music plays now.") {
                    Image(systemName: "headphones").font(.system(size: 20, weight: .bold)).foregroundStyle(Look.soft)
                }
                GuideSign(meaning: "Two arrows forward with Next song: the next song of the music. (One arrow with a bar is Skip: the next task.)") {
                    Image(systemName: "forward.fill").font(.system(size: 20, weight: .bold)).foregroundStyle(Paint.of(5).fill)
                }
                GuideSign(meaning: "Crossed-out speaker with Music off: the list's Spotify music is off for this run.") {
                    Image(systemName: "speaker.slash.fill").font(.system(size: 20, weight: .bold)).foregroundStyle(Paint.of(3).fill)
                }
                GuideSign(meaning: "Single note with Music on: brings that music back.") {
                    Image(systemName: "music.note").font(.system(size: 20, weight: .bold)).foregroundStyle(Paint.of(5).fill)
                }
                GuideSign(meaning: "Microphone line at the bottom of the run screen: the app is listening for Beast, done, Beast, skip and the rest. A crossed-out microphone: the microphone is not allowed.") {
                    Image(systemName: "mic.fill").font(.system(size: 20, weight: .bold)).foregroundStyle(Look.soft)
                }
            }
            card("Lists", symbol: "list.number", tint: Look.orange, ink: Look.soot) {
                GuideSign(meaning: "Play: starts the list.") {
                    Image(systemName: "play.fill").font(.system(size: 20, weight: .black)).foregroundStyle(Paint.of(0).ink)
                        .frame(width: 44, height: 40).background(Paint.of(0).fill, in: RoundedRectangle(cornerRadius: 8))
                }
                GuideSign(meaning: "Flame: a Beast Mode is running now, or this button starts one.") { IconSquare(symbol: "flame.fill", fill: Look.orange, ink: Look.soot, side: 28) }
                GuideSign(meaning: "Bell: this list reminds you.") { IconSquare(symbol: "bell.fill", fill: Look.ochre, ink: Look.soot, side: 28) }
                GuideSign(meaning: "Calendar: this list is in Apple Calendar.") { IconSquare(symbol: "calendar", fill: Paint.of(5).fill, ink: Paint.of(5).ink, side: 28) }
                GuideSign(meaning: "Alarm: a start time, or the next start of your lists.") { IconSquare(symbol: "alarm.fill", fill: Look.ochre, ink: Look.soot, side: 28) }
                GuideSign(meaning: "The list colours are yours to pick. They mean nothing else.") {
                    HStack(spacing: 2) { ForEach(Paint.all) { p in RoundedRectangle(cornerRadius: 2).fill(p.fill).frame(width: 10, height: 20) } }
                }
                GuideSign(meaning: "Lock with Hard (HARD MODE on the run screen, the summary and the log): hard mode, no Pause and no Skip.") {
                    Label("Hard", systemImage: "lock.fill").font(.caption.weight(.heavy)).foregroundStyle(Paint.of(4).ink)
                        .padding(.horizontal, 6).padding(.vertical, 3).background(Paint.of(4).fill, in: RoundedRectangle(cornerRadius: 6))
                }
                GuideSign(meaning: "Archive box: archives a list, or marks an archived one. Archived lists rest: no reminders, not one of the seven.") {
                    IconSquare(symbol: "archivebox.fill", fill: Paint.of(3).fill, ink: Paint.of(3).ink, side: 28)
                }
                GuideSign(meaning: "Turn-back arrow: brings something back — an archived list to the front page, the first seven shouts.") {
                    Image(systemName: "arrow.uturn.backward").font(.system(size: 20, weight: .black)).foregroundStyle(Paint.of(2).fill)
                }
                GuideSign(meaning: "Round arrow with Run again: an archived one-day list gets a new day and comes back.") {
                    Image(systemName: "arrow.clockwise").font(.system(size: 20, weight: .black)).foregroundStyle(Paint.of(5).fill)
                }
                GuideSign(meaning: "Blue tick circle: a PARAGON action chosen for the new list. An empty circle is not chosen.") {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 24, weight: .bold)).foregroundStyle(Paint.of(5).fill)
                }
            }
        }
    }

    private func card<Content: View>(_ title: String, symbol: String, tint: Color, ink: Color = Look.ivory, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                IconSquare(symbol: symbol, fill: tint, ink: ink, side: 28)
                Text(title).beastHeading(tint)
            }
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            content()
        }.beastCard()
    }
}
