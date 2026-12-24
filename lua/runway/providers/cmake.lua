return {
  name = "cmake",
  files = { "CMakeLists.txt" },
  parse = function()
    return {
      { name = "configure", cmd = { "cmake", "-S", ".", "-B", "build" } },
      { name = "build", cmd = { "cmake", "--build", "build" } },
      { name = "test", cmd = { "ctest", "--test-dir", "build" } },
    }
  end,
}
