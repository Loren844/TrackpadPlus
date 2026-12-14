import AppKit

/// Commandes envoyées au lecteur en cours (Musique, Spotify, navigateur…).
enum Media {
    /// Valeurs de MRMediaRemoteCommand.
    enum Command: Int {
        case playPause = 2, next = 4, previous = 5
    }

    enum Outcome: String {
        case sent
        /// La page ne gère pas suivant/précédent (une vidéo YouTube seule, par exemple) :
        /// on a avancé ou reculé de 10 secondes à la place.
        case skipped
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
      const request = $.NSClassFromString('MRNowPlayingRequest');
      let command = parseInt(argv[0]), options = $(), result = 'sent';
      if (command == 4 || command == 5) {
        const list = request.localSupportedCommands, ids = [];
        for (let i = 0; !list.isNil() && i < Number(list.count); i++) ids.push(Number(list.objectAtIndex(i).command));
        const item = request.localNowPlayingItem;
        if (!ids.includes(command) && ids.includes(24) && !item.isNil() && !item.nowPlayingInfo.isNil()) {
          const get = (key) => item.nowPlayingInfo.objectForKey('kMRMediaRemoteNowPlayingInfo' + key);
          const number = (key) => { const v = get(key); return v.isNil() ? 0 : Number(ObjC.unwrap(v)); };
          const stamp = get('Timestamp'), age = stamp.isNil() ? 0 : -Number(stamp.timeIntervalSinceNow);
          let position = number('ElapsedTime') + age * number('PlaybackRate') + (command == 4 ? 10 : -10);
          if (number('Duration') > 0) position = Math.min(position, number('Duration') - 1);
          options = $({ kMRMediaRemoteOptionPlaybackPosition: Math.max(0, position) });
          command = 24; // SeekToPlaybackPosition
          result = 'skipped';
        }
      }
      const ok = $.MRMediaRemoteSendCommand(command, options);
      $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.1));
      return ok ? result : 'failed';
    }
    """

    /// `completion` reçoit nil si rien n'a été envoyé.
    static func send(_ command: Command, completion: @escaping (Outcome?) -> Void) {
        DispatchQueue.global(qos: .userInteractive).async {
            let outcome = run([String(command.rawValue)]).flatMap(Outcome.init)
            DispatchQueue.main.async { completion(outcome) }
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
