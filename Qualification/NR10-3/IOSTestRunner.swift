// SPDX-License-Identifier: Apache-2.0
// NR10.3 qualification runner for the iOS 18 simulator. `xctest` does not
// run SwiftPM-built Swift Testing bundles, so this process loads the test
// bundle binaries and calls Swift Testing's ABI v0 entry point
// (`swt_abiv0_getEntryPoint`), writing each JSON record as one line.
// Usage: IOSTestRunner RECORDS.jsonl BUNDLE_BINARY [BUNDLE_BINARY ...]
import Darwin
import Foundation

typealias EntryPoint = @convention(thin) @Sendable (
    _ configurationJSON: UnsafeRawBufferPointer?,
    _ recordHandler: @escaping @Sendable (_ recordJSON: UnsafeRawBufferPointer) -> Void
) async throws -> Bool
typealias EntryPointGetter = @convention(c) () -> UnsafeRawPointer

final class RecordSink: @unchecked Sendable {
    private let lock = NSLock()
    private let file: UnsafeMutablePointer<FILE>

    init(path: String) {
        guard let file = fopen(path, "w") else { fail("cannot open \(path)") }
        self.file = file
    }

    func write(_ record: UnsafeRawBufferPointer) {
        lock.lock()
        defer { lock.unlock() }
        fwrite(record.baseAddress, 1, record.count, file)
        fputc(0x0A, file)
    }

    func close() {
        lock.lock()
        defer { lock.unlock() }
        fflush(file)
        fclose(file)
    }
}

func fail(_ message: String) -> Never {
    fputs("IOSTestRunner: \(message)\n", stderr)
    exit(2)
}

let arguments = CommandLine.arguments
guard arguments.count >= 3 else { fail("usage: IOSTestRunner RECORDS.jsonl BUNDLE_BINARY...") }
for binary in arguments.dropFirst(2) {
    guard dlopen(binary, RTLD_NOW) != nil else {
        fail("dlopen \(binary): \(dlerror().map { String(cString: $0) } ?? "unknown")")
    }
}
guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "swt_abiv0_getEntryPoint") else {
    fail("swt_abiv0_getEntryPoint not found")
}
let entryPoint = unsafeBitCast(unsafeBitCast(symbol, to: EntryPointGetter.self)(), to: EntryPoint.self)
let sink = RecordSink(path: arguments[1])
let passed = try await entryPoint(nil) { sink.write($0) }
sink.close()
print("IOSTestRunner: Swift Testing reported \(passed ? "success" : "failure")")
exit(passed ? 0 : 1)
