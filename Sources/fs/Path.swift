//
//  Path.swift
//  Noze.io / Macro
//
//  Created by Helge Heß on 6/8/16.
//  Copyright © 2016-2026 ZeeZide GmbH. All rights reserved.
//

import enum MacroCore.process

public enum PathModule: Hashable, Sendable {}
public typealias path = PathModule

public extension PathModule {

  /**
   * The platform specific path segment separator (`\` on Win, `/` on Unix)
   *
   * Note: Windows also accepts `/` as a separator.
   */
  @inlinable static var sep : String {
    #if os(Windows)
      return "\\"
    #else
      return "/"
    #endif
  }

  /// The platform specific `PATH` delimiter, `;` on Windows, `:` on POSIX.
  @inlinable static var delimiter : String {
    #if os(Windows)
      return ";"
    #else
      return ":"
    #endif
  }

  /**
   * Returns the last portion of a path, trailing separators are ignored.
   *
   * Example:
   * ```swift
   * path.basename("/foo/bar/baz.html") // => "baz.html"
   * path.basename("/foo/bar/")         // => "bar"
   * ```
   */
  @inlinable
  static func basename(_ path: String) -> String {
    var path = path
    return path.withUTF8 { u in
      var start = 0, end = -1, matchedSlash = true
      var i = u.count - 1
      while i >= 0 {
        if _isSep(u[i]) { 
          if !matchedSlash { start = i + 1; break } 
        }
        else if end == -1 { matchedSlash = false; end = i + 1 }
        i -= 1
      }
      guard end != -1 else { return "" }
      return String(decoding: u[start..<end], as: UTF8.self)
    }
  }

  /**
   * Returns the last portion of a path, w/o the given extension. The
   * extension is kept if it is the whole basename.
   *
   * Example:
   * ```swift
   * path.basename("/foo/bar/baz.html", ".html") // => "baz"
   * ```
   */
  @inlinable
  static func basename(_ path: String, _ dropExtension: String) -> String {
    let base = basename(path)
    let b = base.utf8, e = dropExtension.utf8
    guard !e.isEmpty, b.count > e.count,
          b.reversed().starts(with: e.reversed()) else { return base }
    return String(decoding: b.dropLast(e.count), as: UTF8.self)
  }

  /**
   * Returns the directory name of a path, trailing separators are ignored.
   *
   * Example:
   * ```swift
   * path.dirname("/foo/bar/baz") // => "/foo/bar"
   * path.dirname("/foo")         // => "/"
   * path.dirname("foo")          // => "."
   * ```
   */
  @inlinable
  static func dirname(_ path: String) -> String {
    var path = path
    return path.withUTF8 { u in
      guard let first = u.first else { return "." }
      let hasRoot = _isSep(first)
      var end = -1, matchedSlash = true
      var i = u.count - 1
      while i >= 1 {
        if _isSep(u[i]) {
          if !matchedSlash { end = i; break }
        }
        else { matchedSlash = false }
        i -= 1
      }
      if end == -1 { return hasRoot ? sep : "." }
      if hasRoot && end == 1 { return sep + sep }
      return String(decoding: u[0..<end], as: UTF8.self)
    }
  }

  /**
   * Returns the last extension in the path, including the dot.
   *
   * Behaviour:
   * - "home"        => ""
   * - "folder/home" => ""
   * - ".gitignore"  => ""  // leading dot, not an extension
   * - "archive."    => "." // trailing dot, extension
   * - "a.tar.gz"    => ".gz"
   */
  @inlinable
  static func extname(_ path: String) -> String {
    var path = path
    return path.withUTF8 { u in
      let dot = UInt8(ascii: ".")
      var startDot = -1, startPart = 0, end = -1, matchedSlash = true
      var preDotState = 0 // 0: no char before the dot, 1: a dot, -1: other
      var i = u.count - 1
      while i >= 0 {
        let c = u[i]
        if _isSep(c) {
          if !matchedSlash { startPart = i + 1; break }
          i -= 1
          continue
        }
        if end == -1 { matchedSlash = false; end = i + 1 }
        if c == dot {
          if startDot == -1 { startDot = i }
          else if preDotState != 1 { preDotState = 1 }
        }
        else if startDot != -1 { preDotState = -1 }
        i -= 1
      }
      if startDot == -1 || end == -1 || preDotState == 0
         || (preDotState == 1 && startDot == end - 1
             && startDot == startPart + 1)
      {
        return ""
      }
      return String(decoding: u[startDot..<end], as: UTF8.self)
    }
  }

  /**
   * Joins the non-empty components using ``sep`` and normalizes the result.
   *
   * Example:
   * ```swift
   * path.join("/foo", "bar", "baz/asdf", "quux", "..")
   * // => "/foo/bar/baz/asdf"
   * ```
   */
  @inlinable
  static func join(_ components: String...) -> String {
    let parts = components.filter { !$0.isEmpty }
    guard !parts.isEmpty else { return "." }
    return normalize(parts.joined(separator: sep))
  }

  /**
   * Resolves the paths from right to left into an absolute path, prepending
   * `process.cwd()` if necessary. The result is normalized and has no
   * trailing separator (unless it is the root).
   *
   * Example:
   * ```swift
   * path.resolve("/foo/bar", "./baz")   // => "/foo/bar/baz"
   * path.resolve("/foo/bar", "/tmp/fi") // => "/tmp/fi"
   * ```
   */
  @inlinable
  static func resolve(_ paths: String...) -> String {
    var resolved = "", absolute = false
    
    func prepend(_ p: String) {
      guard !p.isEmpty else { return }
      resolved = resolved.isEmpty ? p : p + sep + resolved
      if let c = p.utf8.first, _isSep(c) { absolute = true }
    }
    
    for p in paths.reversed() where !absolute { prepend(p) }
    if !absolute { prepend(process.cwd()) } // only call `getcwd` if needed
    
    let res = resolved.withUTF8 {
      _normalizeString($0, allowAboveRoot: !absolute)
    }
    if absolute { return sep + String(decoding: res, as: UTF8.self) }
    return res.isEmpty ? "." : String(decoding: res, as: UTF8.self)
  }

  /**
   * Normalizes a path, resolving `..` and `.` segments and collapsing repeated
   * separators. A trailing separator is preserved.
   *
   * Example:
   * ```swift
   * path.normalize("/foo/bar//baz/../quux")
   * // => "/foo/bar/quux"
   * ```
   */
  @inlinable
  static func normalize(_ path: String) -> String {
    var p = path
    return p.withUTF8 { u in
      guard let first = u.first, let last = u.last else { return "." }
      
      let isAbs = _isSep(first), hasTrailingSep = _isSep(last)
      var res   = _normalizeString(u, allowAboveRoot: !isAbs)
      if res.isEmpty {
        if isAbs { return sep }
        return hasTrailingSep ? "." + sep : "."
      }
      if hasTrailingSep { res.append(contentsOf: sep.utf8) }
      let s = String(decoding: res, as: UTF8.self)
      return isAbs ? sep + s : s
    }
  }

  /// `true` if the path is absolute (`/` on POSIX, drive letter on Win)
  @inlinable
  static func isAbsolute(_ p: String) -> Bool {
    #if os(Windows)
      if p.count >= 3 {
        let c = p.utf8
        let i = c.startIndex
        let second = c.index(after: i)
        let third  = c.index(after: second)
        if c[second] == UInt8(ascii: ":")
           && (c[third] == UInt8(ascii: "/") || c[third] == UInt8(ascii: "\\"))
        {
          return true
        }
      }
      return p.hasPrefix("\\") || p.hasPrefix("/")
    #else
      return p.hasPrefix("/")
    #endif
  }

  /**
   * Returns the relative path from `from` to `to`.
   *
   * Example:
   * ```swift
   * path.relative(from: "/data/test", to: "/data/impl/file")
   * // => "../impl/file"
   * ```
   */
  static func relative(_ from: String, _ to: String) -> String {
    let fromComps = normalize(from)
      .split(separator: "/", omittingEmptySubsequences: true)
    let toComps = normalize(to)
      .split(separator: "/", omittingEmptySubsequences: true)

    var common = 0
    let limit  = min(fromComps.count, toComps.count)
    while common < limit && fromComps[common] == toComps[common] {
      common += 1
    }

    let ups = fromComps.count - common
    var result = ""
    for _ in 0..<ups {
      if !result.isEmpty { result += "/" }
      result += ".."
    }
    for i in common..<toComps.count {
      if !result.isEmpty { result += "/" }
      result += toComps[i]
    }
    return result.isEmpty ? "." : result
  }

  /// Components returned by ``parse(_:)``.
  struct ParsedPath: Hashable, Sendable {

    /// Root of the path (`"/"` or `""`)
    public var root : String
    /// Directory portion
    public var dir  : String
    /// Filename with extension
    public var base : String
    /// Filename without extension
    public var name : String
    /// File extension (including leading dot)
    public var ext  : String

    @inlinable
    public init(root : String, dir: String, base: String, name: String, 
                ext  : String)
    {
      self.root = root
      self.dir  = dir
      self.base = base
      self.ext  = ext
      self.name = name
    }

    /**
     * Parses a path into its components.
     *
     * Example:
     * ```swift
     * let p = path.parse("/home/user/file.txt")
     * // p.root => "/", p.dir => "/home/user"
     * // p.base => "file.txt", p.ext => ".txt"
     * // p.name => "file"
     * ```
     */
    @inlinable
    public init(path p: String) {
      let root = p.hasPrefix("/") ? "/" : "" // TODO: Windows drive letters?
      let dir  = dirname(p)
      let base = basename(p)
      let ext  = extname(p)
      let name = ext.isEmpty ? base : String(base.dropLast(ext.count))
      self.init(root: root, dir: dir, base: base, name: name, ext: ext)
    }
  }

  /**
   * Parses a path into its components.
   *
   * Example:
   * ```swift
   * let p = path.parse("/home/user/file.txt")
   * // p.root => "/", p.dir => "/home/user"
   * // p.base => "file.txt", p.ext => ".txt"
   * // p.name => "file"
   * ```
   */
  @inlinable
  static func parse(_ p: String) -> ParsedPath { ParsedPath(path: p) }
}


extension PathModule {

  /// `/`, and on Windows also `\`.
  @inlinable static func _isSep(_ c: UInt8) -> Bool {
    #if os(Windows)
      return c == UInt8(ascii: "/") || c == UInt8(ascii: "\\")
    #else
      return c == UInt8(ascii: "/")
    #endif
  }

  /**
   * Resolves `.` and `..` segments and collapses separators, the result has no
   * leading or trailing separator.
   *
   * - Parameters:
   *   - path:           The UTF-8 of the path.
   *   - allowAboveRoot: Whether to keep `..` that can't be resolved (relative
   *                     paths).
   * - Returns: The UTF-8 of the normalized path, separated by ``sep``.
   */
  @inlinable
  static func _normalizeString(_ path: UnsafeBufferPointer<UInt8>,
                               allowAboveRoot: Bool)
              -> [ UInt8 ]
  {
    let dot = UInt8(ascii: "."), sepChar = sep.utf8.first ?? UInt8(ascii: "/")
    var res = [ UInt8 ](); res.reserveCapacity(path.count)
    var lastSegmentLength = 0, lastSlash = -1, dots = 0
    var code : UInt8 = 0
    
    for i in 0...path.count {
      if      i < path.count { code = path[i] }
      else if _isSep(code)   { break }
      else                   { code = sepChar }

      guard _isSep(code) else {
        if code == dot && dots != -1 { dots += 1 } else { dots = -1 }
        continue
      }

      if lastSlash == i - 1 || dots == 1 {
          // empty or `.` segment
      }
      else if dots == 2 { // `..` segment
        let endsInDotDot = res.count >= 2 && lastSegmentLength == 2
                        && res[res.count - 1] == dot
                        && res[res.count - 2] == dot
        if !endsInDotDot && !res.isEmpty { // drop the last segment
          if res.count > 2, let idx = res.lastIndex(of: sepChar) {
            res.removeSubrange(idx...)
            lastSegmentLength = 
              res.count - 1 - (res.lastIndex(of: sepChar) ?? -1)
          }
          else {
            res.removeAll(keepingCapacity: true)
            lastSegmentLength = 0
          }
          lastSlash = i
          dots      = 0
          continue
        }
        if allowAboveRoot {
          if !res.isEmpty { res.append(sepChar) }
          res.append(dot);  res.append(dot)
          lastSegmentLength = 2
        }
      }
      else {
        if !res.isEmpty { res.append(sepChar) }
        res.append(contentsOf: path[(lastSlash + 1)..<i])
        lastSegmentLength = i - lastSlash - 1
      }
      lastSlash = i
      dots      = 0
    }
    return res
  }
}
