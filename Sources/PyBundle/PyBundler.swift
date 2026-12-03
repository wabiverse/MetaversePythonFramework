/* --------------------------------------------------------------
 * :: :  M  E  T  A  V  E  R  S  E  :                          ::
 * --------------------------------------------------------------
 * This program is free software; you can redistribute it, and/or
 * modify it under the terms of the GNU General Public License as
 * published by the Free Software Foundation; either version 2 of
 * the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. Check out
 * the GNU General Public License for more details.
 *
 * You should have received a copy for this software license, the
 * GNU General Public License along with this program; or, if not
 * write to the Free Software Foundation, Inc., to the address of
 * 51 Franklin Street, Fifth Floor, Boston, MA 02110-1301, USA.
 *
 *       Copyright (C) 2023 Wabi Foundation. All Rights Reserved.
 * --------------------------------------------------------------
 *  . x x x . o o o . x x x . : : : .    o  x  o    . : : : .
 * -------------------------------------------------------------- */

import Foundation
import Python
import PythonKit
#if os(Windows)
  import WinSDK
#endif

public class PyBundler
{
  public static var shared = PyBundler()

  private init()
  {
    pyInit()
  }

  /// the standard library the interpreter runs from, nil when it uses the system python's own
  public var stdLibPath: String?
  public var libDynloadPath: String?

  public func pyInit()
  {
    guard Py_IsInitialized() == 0 else { return }

    #if os(macOS) || os(iOS) || os(visionOS)
      // apple platforms link the interpreter into the app, so it runs from the standard library bundled here
      #if os(macOS)
        let stdlib = "python/3.11/macOS/python-stdlib"
      #elseif os(visionOS)
        let stdlib = "python/3.11/xrOS/python-stdlib"
      #else
        let stdlib = "python/3.11/iOS/python-stdlib"
      #endif

      guard
        let stdLibPath = Self.resource(stdlib),
        let libDynloadPath = Self.resource("\(stdlib)/lib-dynload")
      else { return }

      self.stdLibPath = stdLibPath
      self.libDynloadPath = libDynloadPath

      setenv("PYTHONHOME", stdLibPath, 1)
      setenv("PYTHONPATH", "\(stdLibPath):\(libDynloadPath)", 1)
    #elseif os(Windows)
      // pythonkit cannot see an already loaded python on windows, so hand it the very dll this links
      if let library = Self.loadedPythonLibrary() {
        _ = library.withCString { _putenv_s("PYTHON_LIBRARY", $0) }
      }
    #endif

    Py_Initialize()
  }

  /// swift-bundler puts the resources of a bundle one folder deeper inside an app
  private static func resource(_ path: String) -> String?
  {
    Bundle.module.path(forResource: path, ofType: nil)
      ?? Bundle.module.path(forResource: "Contents/Resources/\(path)", ofType: nil)
  }

  #if os(Windows)
    /// the path of the python dll py_initialize was linked from
    private static func loadedPythonLibrary() -> String?
    {
      var module: HMODULE?
      let flags = DWORD(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT)
      let address = unsafeBitCast(Py_Initialize as @convention(c) () -> Void, to: LPCWSTR.self)
      guard GetModuleHandleExW(flags, address, &module).boolValue else { return nil }

      var path = [WCHAR](repeating: 0, count: Int(MAX_PATH) * 4)
      let count = GetModuleFileNameW(module, &path, DWORD(path.count))
      guard count > 0 else { return nil }

      return String(decoding: path[..<Int(count)], as: UTF16.self)
    }
  #endif

  public func pyInfo()
  {
    let sys = Python.import("sys")
    print("Python v\(sys.version_info.major).\(sys.version_info.minor)")
    print("Python Version: \(sys.version)")
    print("Python Encoding: \(sys.getdefaultencoding().upper())")
    print("Python Path: \(sys.path)")
  }
}
