import Darwin
import Foundation

// WinDock / Catalina compatibility shims for Swift 5.3 (Command Line Tools 12.4).

// MARK: - libproc

// `proc_pidinfo` and `proc_pidpath` live in libSystem on every macOS version, but
// the Swift 5.3 SDK overlay does not export <libproc.h>. Resolve them at run time.

private typealias ProcPidInfoFunction = @convention(c) (Int32, Int32, UInt64, UnsafeMutableRawPointer?, Int32) -> Int32
private typealias ProcPidPathFunction = @convention(c) (Int32, UnsafeMutableRawPointer?, UInt32) -> Int32

/// `RTLD_DEFAULT` from <dlfcn.h>: search every image loaded in the process.
private let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)

private let procPidInfoFunction: ProcPidInfoFunction? = {
    guard let symbol = dlsym(rtldDefault, "proc_pidinfo") else {
        return nil
    }
    return unsafeBitCast(symbol, to: ProcPidInfoFunction.self)
}()

private let procPidPathFunction: ProcPidPathFunction? = {
    guard let symbol = dlsym(rtldDefault, "proc_pidpath") else {
        return nil
    }
    return unsafeBitCast(symbol, to: ProcPidPathFunction.self)
}()

/// Same signature and result as libproc's `proc_pidinfo`; returns 0 if unavailable.
func proc_pidinfo(
    _ pid: Int32,
    _ flavor: Int32,
    _ arg: UInt64,
    _ buffer: UnsafeMutableRawPointer?,
    _ bufferSize: Int32
) -> Int32 {
    guard let function = procPidInfoFunction else {
        return 0
    }
    return function(pid, flavor, arg, buffer, bufferSize)
}

/// Same signature and result as libproc's `proc_pidpath`; returns 0 if unavailable.
func proc_pidpath(_ pid: Int32, _ buffer: UnsafeMutableRawPointer?, _ bufferSize: UInt32) -> Int32 {
    guard let function = procPidPathFunction else {
        return 0
    }
    return function(pid, buffer, bufferSize)
}

// MARK: - Unaligned loads

#if !swift(>=5.7)
extension UnsafeRawBufferPointer {
    /// Back-port of the Swift 5.7 standard-library method for trivial types.
    func loadUnaligned<T>(fromByteOffset offset: Int = 0, as type: T.Type) -> T {
        precondition(offset >= 0 && offset + MemoryLayout<T>.size <= count, "loadUnaligned out of bounds")
        let storage = UnsafeMutablePointer<T>.allocate(capacity: 1)
        defer { storage.deallocate() }
        memcpy(storage, baseAddress! + offset, MemoryLayout<T>.size)
        return storage.pointee
    }
}
#endif
