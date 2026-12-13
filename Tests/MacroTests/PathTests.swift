import XCTest
@testable import MacroCore
@testable import fs

final class PathTests: XCTestCase {
  
  override class func setUp() {
    disableAtExitHandler()
    super.setUp()
  }
  
  func testSeparatorAndDelimiter() {
    #if os(Windows)
      XCTAssertEqual(path.sep,       "\\")
      XCTAssertEqual(path.delimiter, ";")
    #else
      XCTAssertEqual(path.sep,       "/")
      XCTAssertEqual(path.delimiter, ":")
    #endif
  }

  func testBasename() {
    XCTAssertEqual(path.basename("hello"),          "hello")
    XCTAssertEqual(path.basename("dir/hello"),      "hello")
    XCTAssertEqual(path.basename("/dir/hello"),     "hello")
    XCTAssertEqual(path.basename("/dir/hello.gif"), "hello.gif")
    XCTAssertEqual(path.basename("/dir/hello/"),    "hello")
    XCTAssertEqual(path.basename("/dir/hello//"),   "hello")
    XCTAssertEqual(path.basename("/"),              "")
    XCTAssertEqual(path.basename("//"),             "")
    XCTAssertEqual(path.basename(""),               "")
    XCTAssertEqual(path.basename(".."),             "..")
    XCTAssertEqual(path.basename("x/.."),           "..")
    XCTAssertEqual(path.basename("/dir/hëllo"),     "hëllo")
  }
  
  func testBasenameWithDrop() {
    XCTAssertEqual(path.basename("hello",          ".gif"), "hello")
    XCTAssertEqual(path.basename("dir/hello",      ".gif"), "hello")
    XCTAssertEqual(path.basename("/dir/hello",     ".gif"), "hello")
    XCTAssertEqual(path.basename("/dir/hello.gif", ".gif"), "hello")
    XCTAssertEqual(path.basename("aaa/bbb",        "bbb"),  "bbb")
    XCTAssertEqual(path.basename("/a/b.gif/",      ".gif"), "b")
    XCTAssertEqual(path.basename("/a/b.gif",       ""),     "b.gif")
  }

  func testDirname() {
    XCTAssertEqual(path.dirname("hello"),          ".")
    XCTAssertEqual(path.dirname("dir/hello"),      "dir")
    XCTAssertEqual(path.dirname("/dir/hello"),     "/dir")
    XCTAssertEqual(path.dirname("/dir/sub/hello"), "/dir/sub")
    XCTAssertEqual(path.dirname("/dir/hello/"),    "/dir")
    XCTAssertEqual(path.dirname("/hello"),         "/")
    XCTAssertEqual(path.dirname("/"),              "/")
    XCTAssertEqual(path.dirname("//"),             "/")
    XCTAssertEqual(path.dirname(""),               ".")
    XCTAssertEqual(path.dirname("."),              ".")
    XCTAssertEqual(path.dirname(".."),             ".")
    XCTAssertEqual(path.dirname("x/.."),           "x")
    XCTAssertEqual(path.dirname("a.b/home"),       "a.b")
    XCTAssertEqual(path.dirname("/dïr/hello"),     "/dïr")
  }

  func testExtname() {
    XCTAssertEqual(path.extname("home"),        "")
    XCTAssertEqual(path.extname("folder/home"), "")
    XCTAssertEqual(path.extname(".gitignore"),  "")  // leading dot, not an ext
    XCTAssertEqual(path.extname("archive."),    ".") // trailing dot, extension
    XCTAssertEqual(path.extname("image.gif"),   ".gif")
    XCTAssertEqual(path.extname("a.b/home"),    "")
    XCTAssertEqual(path.extname("/a/b.txt/"),   ".txt")
    XCTAssertEqual(path.extname("file.tar.gz"), ".gz")
    XCTAssertEqual(path.extname("."),           "")
    XCTAssertEqual(path.extname(".."),          "")
    XCTAssertEqual(path.extname("a/.hidden"),   "")
    XCTAssertEqual(path.extname("a/..b"),       ".b")
    XCTAssertEqual(path.extname("/"),           "")
    XCTAssertEqual(path.extname(""),            "")
    XCTAssertEqual(path.extname("ü.tëxt"),      ".tëxt")
  }

  func testJoin() {
    XCTAssertEqual(path.join(),                  ".")
    XCTAssertEqual(path.join(""),                ".")
    XCTAssertEqual(path.join("", ""),            ".")
    XCTAssertEqual(path.join("a"),               "a")
    XCTAssertEqual(path.join("a//b"),            "a/b")
    XCTAssertEqual(path.join("/a", "b"),         "/a/b")
    XCTAssertEqual(path.join("a/", "b/"),        "a/b/")
    XCTAssertEqual(path.join("/a", "../b"),      "/b")
    XCTAssertEqual(path.join("a", "..", ".."),   "..")
    XCTAssertEqual(path.join("/", "x"),          "/x")
    XCTAssertEqual(path.join("a", "", "b"),      "a/b")
    XCTAssertEqual(path.join("/a/b", "/c"),      "/a/b/c")
    XCTAssertEqual(path.join("..", "a"),         "../a")
    XCTAssertEqual(path.join("./"),              "./")
  }

  func testNormalize() {
    XCTAssertEqual(path.normalize(""),                      ".")
    XCTAssertEqual(path.normalize("/"),                     "/")
    XCTAssertEqual(path.normalize("//"),                    "/")
    XCTAssertEqual(path.normalize("/foo/bar//baz/../quux"), "/foo/bar/quux")
    XCTAssertEqual(path.normalize("./"),                    "./")
    XCTAssertEqual(path.normalize("../a"),                  "../a")
    XCTAssertEqual(path.normalize("a/../.."),               "..")
    XCTAssertEqual(path.normalize("a/./b/"),                "a/b/")
    XCTAssertEqual(path.normalize("/../a"),                 "/a")
    XCTAssertEqual(path.normalize("/a/b/../../.."),         "/")
    XCTAssertEqual(path.normalize("a/.."),                  ".")
    XCTAssertEqual(path.normalize("foo/../../bar"),         "../bar")
    XCTAssertEqual(path.normalize("/./"),                   "/")
    XCTAssertEqual(path.normalize(".."),                    "..")
    XCTAssertEqual(path.normalize("."),                     ".")
    XCTAssertEqual(path.normalize("a/b/../c/./d/"),         "a/c/d/")
    XCTAssertEqual(path.normalize("/x/ü/../ë"),             "/x/ë")
  }

  func testResolve() {
    XCTAssertEqual(path.resolve("/a", "b"),               "/a/b")
    XCTAssertEqual(path.resolve("/a", "/b", "c"),         "/b/c")
    XCTAssertEqual(path.resolve("/a/b/", "../c/"),        "/a/c")
    XCTAssertEqual(path.resolve("/"),                     "/")
    XCTAssertEqual(path.resolve("/a/../.."),              "/")
    XCTAssertEqual(path.resolve("/a", "./b/./c/.."),      "/a/b")
    XCTAssertEqual(path.resolve("x"),  path.join(process.cwd(), "x"))
    XCTAssertEqual(path.resolve(""),   path.resolve(process.cwd()))
    XCTAssertEqual(path.resolve(),     path.resolve(process.cwd()))
  }

  func testRelative() {
    XCTAssertEqual(path.relative("/data/test", "/data/impl/file"),
                   "../impl/file")
  }

  static let allTests = [
    ( "testBasename"         , testBasename         ),
    ( "testBasenameWithDrop" , testBasenameWithDrop ),
    ( "testDirname"          , testDirname          ),
    ( "testExtname"          , testExtname          )
  ]
}
