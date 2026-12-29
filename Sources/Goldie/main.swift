import AppKit
import GoldieCore

if CommandLine.arguments.contains("--self-test") {
    var problems = runSelfTest()
    if dogPictureFiles() == nil { problems.append("the dog pictures are missing from the app") }
    for picture in Picture.allCases where picture.load() == nil { problems.append("the picture \(picture.rawValue) is missing from the app") }
    problems.forEach { print("FAILED: \($0)") }
    if problems.isEmpty { print("Self-test passed") }
    exit(problems.isEmpty ? 0 : 1)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
