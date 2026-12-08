import AVFoundation
import AVKit
import Flutter
import UIKit

/// Player nativo (AVPlayer) para o iPhone: é o que dá AirPlay e PiP.
/// Canal `iptv/avplayer` (comandos), `iptv/avplayer/events/<id>` (estado) e
/// as views `iptv/avplayer-view` (vídeo) e `iptv/airplay-button`.
final class AvPlayerPlugin: NSObject, FlutterPlugin {
  private let messenger: FlutterBinaryMessenger
  private var players: [Int: AvPlayerController] = [:]
  private var nextId = 1

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let plugin = AvPlayerPlugin(messenger: registrar.messenger())
    let channel = FlutterMethodChannel(name: "iptv/avplayer", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(plugin, channel: channel)
    registrar.register(AvPlayerViewFactory(plugin: plugin), withId: "iptv/avplayer-view")
    registrar.register(AirPlayButtonFactory(), withId: "iptv/airplay-button")
  }

  func controller(_ id: Int) -> AvPlayerController? { players[id] }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    if call.method == "create" {
      let id = nextId
      nextId += 1
      players[id] = AvPlayerController(id: id, messenger: messenger)
      result(id)
      return
    }
    guard let id = args["id"] as? Int, let player = players[id] else {
      result(FlutterError(code: "no_player", message: "Player \(args["id"] ?? "?") não existe", details: nil))
      return
    }
    switch call.method {
    case "open":
      guard let raw = args["url"] as? String, let url = URL(string: raw) else {
        result(FlutterError(code: "bad_url", message: "URL inválida", details: nil))
        return
      }
      player.open(url: url, startMs: args["startMs"] as? Int ?? 0)
    case "playOrPause": player.playOrPause()
    case "seek": player.seek(ms: args["ms"] as? Int ?? 0)
    case "selectAudio": player.select(.audible, index: args["index"] as? Int)
    case "selectSubtitle": player.select(.legible, index: args["index"] as? Int)
    case "stop": player.stop()
    case "startPip": player.startPip()
    case "dispose":
      player.dispose()
      players[id] = nil
    default:
      result(FlutterMethodNotImplemented)
      return
    }
    result(nil)
  }
}

final class AvPlayerController: NSObject, FlutterStreamHandler, AVPictureInPictureControllerDelegate {
  let player = AVPlayer()
  private let events: FlutterEventChannel
  private var sink: FlutterEventSink?
  private var pip: AVPictureInPictureController?
  private var timeObserver: Any?
  private var observations: [NSKeyValueObservation] = []
  private var itemObservations: [NSKeyValueObservation] = []
  private var notifications: [NSObjectProtocol] = []
  private var pendingStart: CMTime?
  private var audioOptions: [AVMediaSelectionOption] = []
  private var subtitleOptions: [AVMediaSelectionOption] = []

  init(id: Int, messenger: FlutterBinaryMessenger) {
    events = FlutterEventChannel(name: "iptv/avplayer/events/\(id)", binaryMessenger: messenger)
    super.init()
    events.setStreamHandler(self)
    player.allowsExternalPlayback = true
    player.usesExternalPlaybackWhileExternalScreenIsActive = true
    // Sem isto o iOS pausa o vídeo quando o app vai para o fundo.
    player.audiovisualBackgroundPlaybackPolicy = .continuesIfPossible
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    try? AVAudioSession.sharedInstance().setActive(true)

    timeObserver = player.addPeriodicTimeObserver(
      forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main
    ) { [weak self] time in
      guard time.isNumeric else { return }
      self?.send("position", Int(time.seconds * 1000))
    }
    observations.append(player.observe(\.timeControlStatus, options: [.initial, .new]) { [weak self] p, _ in
      self?.send("playing", p.timeControlStatus == .playing)
      self?.send("buffering", p.timeControlStatus == .waitingToPlayAtSpecifiedRate)
    })
  }

  // MARK: - Eventos

  func onListen(withArguments arguments: Any?, eventSink: @escaping FlutterEventSink) -> FlutterError? {
    sink = eventSink
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  private func send(_ event: String, _ value: Any?) {
    sink?(["e": event, "v": value ?? NSNull()])
  }

  // MARK: - Comandos

  func open(url: URL, startMs: Int) {
    let item = AVPlayerItem(url: url)
    pendingStart = startMs > 0 ? CMTime(value: CMTimeValue(startMs), timescale: 1000) : nil
    watch(item)
    player.replaceCurrentItem(with: item)
    send("buffering", true)
    player.play()
  }

  private func watch(_ item: AVPlayerItem) {
    itemObservations = []
    notifications.forEach(NotificationCenter.default.removeObserver)
    notifications = []

    itemObservations.append(item.observe(\.status, options: [.new]) { [weak self] item, _ in
      DispatchQueue.main.async { self?.statusChanged(item) }
    })
    let center = NotificationCenter.default
    notifications.append(center.addObserver(
      forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
    ) { [weak self] _ in
      self?.send("completed", true)
    })
    notifications.append(center.addObserver(
      forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main
    ) { [weak self] note in
      let error = note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? NSError
      self?.send("error", error?.localizedDescription ?? "Falha na reprodução")
    })
  }

  private func statusChanged(_ item: AVPlayerItem) {
    guard item === player.currentItem else { return }
    switch item.status {
    case .readyToPlay:
      let d = item.duration
      // Ao vivo: duração indefinida → 0.
      send("duration", d.isNumeric && !d.isIndefinite ? Int(d.seconds * 1000) : 0)
      if let start = pendingStart {
        pendingStart = nil
        player.seek(to: start, toleranceBefore: .zero, toleranceAfter: .zero)
      }
      loadTracks(item)
    case .failed:
      send("error", item.error?.localizedDescription ?? "Não foi possível abrir o vídeo")
    default:
      break
    }
  }

  private func loadTracks(_ item: AVPlayerItem) {
    let asset = item.asset
    Task { @MainActor [weak self] in
      let audio = try? await asset.loadMediaSelectionGroup(for: .audible)
      let legible = try? await asset.loadMediaSelectionGroup(for: .legible)
      guard let self, item === self.player.currentItem else { return }
      self.audioOptions = audio?.options ?? []
      self.subtitleOptions = legible?.options.filter { !$0.hasMediaCharacteristic(.containsOnlyForcedSubtitles) } ?? []
      self.sendTracks()
    }
  }

  private func sendTracks() {
    guard let item = player.currentItem else { return }
    func label(_ o: AVMediaSelectionOption) -> String {
      let lang = o.locale.flatMap { Locale.current.localizedString(forIdentifier: $0.identifier) }
      return lang.map { o.displayName == $0 ? $0 : "\(o.displayName) • \($0)" } ?? o.displayName
    }
    func selected(_ c: AVMediaCharacteristic, _ options: [AVMediaSelectionOption]) -> Int? {
      guard let group = item.asset.mediaSelectionGroup(forMediaCharacteristic: c),
            let current = item.currentMediaSelection.selectedMediaOption(in: group) else { return nil }
      return options.firstIndex(of: current)
    }
    sink?([
      "e": "tracks",
      "audio": audioOptions.map(label),
      "subtitles": subtitleOptions.map(label),
      "selectedAudio": selected(.audible, audioOptions).map { $0 as Any } ?? NSNull(),
      "selectedSubtitle": selected(.legible, subtitleOptions).map { $0 as Any } ?? NSNull(),
    ])
  }

  func select(_ characteristic: AVMediaCharacteristic, index: Int?) {
    guard let item = player.currentItem,
          let group = item.asset.mediaSelectionGroup(forMediaCharacteristic: characteristic) else { return }
    let options = characteristic == .audible ? audioOptions : subtitleOptions
    if let index, index >= 0, index < options.count {
      item.select(options[index], in: group)
    } else if characteristic == .legible {
      item.select(nil, in: group)
    }
    sendTracks()
  }

  func playOrPause() {
    if player.timeControlStatus == .paused { player.play() } else { player.pause() }
  }

  func seek(ms: Int) {
    player.seek(to: CMTime(value: CMTimeValue(ms), timescale: 1000))
  }

  func stop() {
    player.pause()
    player.replaceCurrentItem(with: nil)
  }

  // MARK: - PiP

  func attach(_ layer: AVPlayerLayer) {
    layer.player = player
  }

  /// Chamado quando a camada já está numa janela: antes disso o PiP não fica "possível".
  func enablePip(_ layer: AVPlayerLayer) {
    guard pip == nil else { return }
    guard AVPictureInPictureController.isPictureInPictureSupported() else {
      NSLog("[AvPlayer] PiP não suportado neste aparelho")
      return
    }
    let controller = AVPictureInPictureController(playerLayer: layer)
    controller?.delegate = self
    // Sai do app tocando → continua numa janelinha.
    controller?.canStartPictureInPictureAutomaticallyFromInline = true
    pip = controller
  }

  func startPip() {
    guard let pip else {
      NSLog("[AvPlayer] PiP sem controlador")
      return
    }
    NSLog("[AvPlayer] PiP possível: \(pip.isPictureInPicturePossible), ativo: \(pip.isPictureInPictureActive)")
    if pip.isPictureInPictureActive { pip.stopPictureInPicture() } else { pip.startPictureInPicture() }
  }

  func pictureInPictureController(
    _ controller: AVPictureInPictureController,
    failedToStartPictureInPictureWithError error: Error
  ) {
    NSLog("[AvPlayer] PiP falhou: \(error.localizedDescription)")
  }

  func pictureInPictureController(
    _ controller: AVPictureInPictureController,
    restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completion: @escaping (Bool) -> Void
  ) {
    completion(true)
  }

  func dispose() {
    pip?.stopPictureInPicture()
    pip = nil
    if let timeObserver { player.removeTimeObserver(timeObserver) }
    timeObserver = nil
    observations = []
    itemObservations = []
    notifications.forEach(NotificationCenter.default.removeObserver)
    notifications = []
    stop()
    events.setStreamHandler(nil)
    sink = nil
  }
}

// MARK: - Views

final class PlayerLayerView: UIView {
  override class var layerClass: AnyClass { AVPlayerLayer.self }
  var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
  var onWindow: (() -> Void)?

  override func didMoveToWindow() {
    super.didMoveToWindow()
    if window != nil { onWindow?() }
  }
}

final class AvPlayerPlatformView: NSObject, FlutterPlatformView {
  private let content = PlayerLayerView()

  init(controller: AvPlayerController?) {
    super.init()
    content.backgroundColor = .black
    content.playerLayer.videoGravity = .resizeAspect
    controller?.attach(content.playerLayer)
    let layer = content.playerLayer
    content.onWindow = { [weak controller] in controller?.enablePip(layer) }
  }

  func view() -> UIView { content }
}

final class AvPlayerViewFactory: NSObject, FlutterPlatformViewFactory {
  private weak var plugin: AvPlayerPlugin?

  init(plugin: AvPlayerPlugin) {
    self.plugin = plugin
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    let id = (args as? [String: Any])?["id"] as? Int ?? -1
    return AvPlayerPlatformView(controller: plugin?.controller(id))
  }
}

final class AirPlayButtonFactory: NSObject, FlutterPlatformViewFactory {
  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    AirPlayButton()
  }
}

final class AirPlayButton: NSObject, FlutterPlatformView {
  private let picker = AVRoutePickerView()

  override init() {
    super.init()
    picker.tintColor = .white
    picker.activeTintColor = .systemTeal
    picker.prioritizesVideoDevices = true
    picker.backgroundColor = .clear
  }

  func view() -> UIView { picker }
}
