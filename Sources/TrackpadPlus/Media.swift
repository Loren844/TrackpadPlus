import AppKit

/// Commandes envoyées au lecteur en cours (Musique, Spotify, navigateur…).
enum Media {
    /// Valeurs de MRMediaRemoteCommand.
    enum Command: Int {
        case playPause = 2, next = 4, previous = 5
    }

    /// Depuis macOS 15.4, seuls les programmes d'Apple peuvent dialoguer avec
    /// MediaRemote : on passe donc par osascript. Aucune autorisation n'est demandée.
    /// Sans lecteur ouvert, rien n'est envoyé, sinon macOS lancerait Musique.
    private static let script = """
    function run(argv) {
      ObjC.import('Foundation');
      $.NSBundle.bundleWithPath('/System/Library/PrivateFrameworks/MediaRemote.framework/').load;
      const path = $.NSClassFromString('MRNowPlayingRequest').localNowPlayingPlayerPath;
      if (path.isNil() || path.client.isNil() || !ObjC.unwrap(path.client.bundleIdentifier)) return 'none';
      if (argv.length == 0) return 'player';
      ObjC.bindFunction('MRMediaRemoteSendCommand', ['bool', ['int', 'id']]);
      const ok = $.MRMediaRemoteSendCommand(parseInt(argv[0]), $());
      $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.1));
      return ok ? 'sent' : 'failed';
    }
    """

    /// `completion` reçoit vrai si la commande est partie.
    static func send(_ command: Command, completion: @escaping (Bool) -> Void) {
        DispatchQueue.global(qos: .userInteractive).async {
            let sent = run([String(command.rawValue)]) == "sent"
            DispatchQueue.main.async { completion(sent) }
        }
    }

    /// Indique si une app a un média en cours ou en pause. nil si macOS ne répond pas.
    static func hasPlayer() -> Bool? {
        switch run([]) {
        case "player": return true
        case "none": return false
        default: return nil
        }
    }

    private static func run(_ arguments: [String]) -> String? {
        let result = Shell.run("/usr/bin/osascript", ["-l", "JavaScript", "-e", script] + arguments, timeout: 2)
        return result.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    }
}

enum Shell {
    /// Lance un outil et renvoie sa sortie, ou nil s'il échoue ou dépasse le délai.
    static func run(_ tool: String, _ arguments: [String], timeout: Double) -> String? {
        let process = Process(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout) { if process.isRunning { process.terminate() } }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return process.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil
    }
}
