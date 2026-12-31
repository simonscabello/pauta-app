import XCTest

@testable import Runner

/// O mesmo que o `SequencerTest.kt` confere no Android.
class RunnerTests: XCTestCase {
  private let sr = 48000

  private func render(
    _ seq: Sequencer, _ frames: Int, block: Int = 480
  ) -> (samples: [Float], beats: [(at: Int, beat: Int, count: Int)]) {
    var samples = [Float](repeating: 0, count: frames)
    var beats: [(at: Int, beat: Int, count: Int)] = []
    samples.withUnsafeMutableBufferPointer { all in
      for start in stride(from: 0, to: frames, by: block) {
        let part = UnsafeMutableBufferPointer(
          rebasing: all[start..<min(start + block, frames)])
        seq.render(part) { beats.append((start, $0, $1)) }
      }
    }
    return (samples, beats)
  }

  private func sequencer(_ settings: Sequencer.Settings) -> Sequencer {
    let seq = Sequencer(sampleRate: Double(sr))
    seq.configure(settings)
    return seq
  }

  func testBeatsDoNotDrift() {
    let (_, beats) = render(sequencer(.init(bpm: 137, beats: 4)), sr * 60, block: 1)
    XCTAssertEqual(beats.count, 137)
    for (n, beat) in beats.enumerated() {
      let ideal = Double(n) * Double(sr) * 60 / 137
      XCTAssertTrue((0...1).contains(Double(beat.at) - ideal), "tempo \(n) em \(beat.at)")
    }
    XCTAssertEqual(beats.prefix(6).map(\.beat), [0, 1, 2, 3, 0, 1])
  }

  func testCountInRunsBeforeTheClickAndMutedBeatsAreSilent() throws {
    let seq = sequencer(.init(bpm: 120, beats: 3, accents: [2, 2, 2], countIn: 2))
    let (samples, beats) = render(seq, sr * 5, block: 1)
    XCTAssertEqual(beats.prefix(8).map(\.count), [6, 5, 4, 3, 2, 1, 0, 0])
    XCTAssertEqual(beats.prefix(8).map(\.beat), [0, 1, 2, 0, 1, 2, 0, 1])
    XCTAssertEqual(try XCTUnwrap(beats.dropFirst(6).first).at, sr / 2 * 6)
    XCTAssertTrue(samples[..<(sr / 2)].contains { $0 != 0 })
    XCTAssertTrue(samples[(sr / 2 * 6)...].allSatisfy { $0 == 0 })
  }

  func testEveryVoiceSounds() {
    for voice in 0...3 {
      let seq = sequencer(
        .init(bpm: 60, beats: 2, subdivision: 2, accents: [0, 2], voice: voice))
      let (samples, _) = render(seq, sr * 2)
      XCTAssertTrue(samples[..<sr].contains { $0 != 0 }, "timbre \(voice)")
      XCTAssertTrue(samples[sr...].allSatisfy { $0 == 0 }, "tempo mudo, timbre \(voice)")
    }
  }
}
