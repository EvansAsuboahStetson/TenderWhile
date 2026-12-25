#if DEBUG
  import Metal
  import OSLog

  // Opt-in, aggregate timing only. Never record room content or user identifiers.
  @MainActor enum FrameProbe {
    private static let enabled = CommandLine.arguments.contains("-profileFrames")
    private static let log = Logger(subsystem: "TenderWhile", category: "Frames")
    private static var samples: [String: [Double]] = [:]

    static func observe(_ command: MTLCommandBuffer, surface: String) {
      guard enabled else { return }
      command.addCompletedHandler { buffer in
        guard buffer.status == .completed else { return }
        let elapsed = (buffer.gpuEndTime - buffer.gpuStartTime) * 1000
        guard elapsed.isFinite, elapsed > 0 else { return }
        Task { @MainActor in
          samples[surface, default: []].append(elapsed)
          guard let values = samples[surface], values.count == 120 else { return }
          samples[surface] = []
          let sorted = values.sorted()
          let median = (sorted[59] + sorted[60]) / 2
          log.notice("\(surface, privacy: .public) GPU ms median \(median) p95 \(sorted[113])")
        }
      }
    }
  }
#endif
