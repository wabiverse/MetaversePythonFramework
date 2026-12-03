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
import PythonKit
import XCTest
@testable import PyBundle

final class PyBundleTests: XCTestCase
{
  func testPyInit()
  {
    PyBundler.shared.pyInit()
    PyBundler.shared.pyInfo()

    let sys = Python.import("sys")
    XCTAssertEqual(Int(sys.version_info.major), 3)
    XCTAssertEqual(Int(Python.import("math").factorial(5)), 120)
  }

  #if os(macOS) || os(iOS) || os(visionOS)
    func testBundledStandardLibrary() throws
    {
      PyBundler.shared.pyInit()

      let stdLibPath = try XCTUnwrap(PyBundler.shared.stdLibPath)
      XCTAssertTrue(FileManager.default.fileExists(atPath: stdLibPath))

      let pythonPath = try XCTUnwrap(ProcessInfo.processInfo.environment["PYTHONPATH"])
      for path in pythonPath.components(separatedBy: ":")
      {
        XCTAssertTrue(FileManager.default.fileExists(atPath: path))
      }

      // the interpreter must run from the bundle, never from a python installed on the machine
      let prefix = PythonKit.Python.import("sys")[dynamicMember: "prefix"].description
      XCTAssertTrue(prefix.hasPrefix(stdLibPath), prefix)
    }
  #endif
}
