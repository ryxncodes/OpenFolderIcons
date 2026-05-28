import Foundation

struct FinderViewSnapshot: Sendable {
    let path: String
    let view: String
}

struct FinderViewPreserver: Sendable {
    func captureFrontWindow() -> FinderViewSnapshot? {
        let script = """
        tell application "Finder"
          if (count of Finder windows) is 0 then return ""
          set w to front Finder window
          set folderPath to POSIX path of (target of w as alias)
          set viewName to current view of w as string
          return folderPath & linefeed & viewName
        end tell
        """

        guard let output = runAppleScript(script) else { return nil }
        let parts = output.split(separator: "\n", maxSplits: 1).map(String.init)
        guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else { return nil }
        return FinderViewSnapshot(path: parts[0], view: parts[1])
    }

    func restore(_ snapshot: FinderViewSnapshot?) {
        guard let snapshot else { return }
        let escapedPath = snapshot.path.replacingOccurrences(of: "\"", with: "\\\"")
        let viewExpression = appleScriptViewExpression(for: snapshot.view)
        let script = """
        tell application "Finder"
          repeat with w in Finder windows
            try
              if POSIX path of (target of w as alias) is "\(escapedPath)" then
                set current view of w to \(viewExpression)
              end if
            end try
          end repeat
        end tell
        """
        _ = runAppleScript(script)
    }

    func setIconView(for folderURLs: [URL]) {
        guard !folderURLs.isEmpty else { return }
        let pathList = folderURLs
            .map { $0.path.replacingOccurrences(of: "\"", with: "\\\"") }
            .map { "\"\($0)\"" }
            .joined(separator: ", ")

        let script = """
        set folderPaths to {\(pathList)}
        tell application "Finder"
          repeat with folderPath in folderPaths
            repeat with w in Finder windows
              try
                if POSIX path of (target of w as alias) is folderPath then
                  set current view of w to icon view
                end if
              end try
            end repeat
          end repeat
        end tell
        """
        _ = runAppleScript(script)
    }

    func refresh(folderURLs: [URL]) {
        guard !folderURLs.isEmpty else { return }
        let pathList = folderURLs
            .map { $0.path.replacingOccurrences(of: "\"", with: "\\\"") }
            .map { "\"\($0)\"" }
            .joined(separator: ", ")

        let script = """
        set folderPaths to {\(pathList)}
        tell application "Finder"
          set affectedAliases to {}
          repeat with folderPath in folderPaths
            try
              set folderAlias to POSIX file folderPath as alias
              set end of affectedAliases to folderAlias
              update folderAlias
            end try
          end repeat

          repeat with w in Finder windows
            try
              set originalTarget to target of w
              set originalView to current view of w
              set shouldRefresh to false

              repeat with folderAlias in affectedAliases
                try
                  set parentFolder to container of folderAlias
                  if originalTarget is parentFolder then set shouldRefresh to true
                  if originalTarget is folderAlias then set shouldRefresh to true
                end try
              end repeat

              if shouldRefresh then
                set bounceTarget to container of originalTarget
                set target of w to bounceTarget
                delay 0.08
                set target of w to originalTarget
                set current view of w to originalView
              end if
            end try
          end repeat

          repeat with folderAlias in affectedAliases
            try
              select folderAlias
            end try
          end repeat

          activate
        end tell
        """
        _ = runAppleScript(script)
    }

    private func appleScriptViewExpression(for view: String) -> String {
        switch view {
        case "icon view":
            "icon view"
        case "list view":
            "list view"
        case "column view":
            "column view"
        case "flow view":
            "flow view"
        default:
            "icon view"
        }
    }

    private func runAppleScript(_ script: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]

        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return nil
        }

        guard process.terminationStatus == 0 else { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
